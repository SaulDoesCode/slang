"""Exercise the linked executable, including copy-on-write and mixed backends."""
import argparse
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
EXT = ".exe" if os.name == "nt" else ""
S3 = ROOT / "target/release" / ("s3" + EXT)
OUT = ROOT / "target/llvm/linked"


def run(*args, stdin=b"", trace=False):
    env = dict(os.environ)
    if trace:
        env["S_FORKS"] = "1"
    result = subprocess.run(args, cwd=ROOT, env=env, input=stdin, capture_output=True, timeout=180)
    if result.returncode or b"built with the machine" in result.stderr:
        raise SystemExit(f"{args} failed or used the machine\n{result.stderr.decode()}")
    return result


def compare(source, cases, markers):
    host = OUT / (Path(source).stem + EXT)
    native = OUT / (Path(source).stem + "-native" + EXT)
    run(S3, "native", source, "-o", native)
    run(S3, "llvm", source, "-o", host)
    for case in cases:
        args = [str(x) for x in case]
        expected = run(S3, "run", source, *args).stdout
        linked = run(host, *args, trace=True)
        if linked.stdout != expected or run(native, *args).stdout != expected:
            raise SystemExit(f"Output mismatch for {source} {args}")
        for marker in markers:
            if marker not in linked.stderr:
                raise SystemExit(f"Missing {marker!r} for {source} {args}: {linked.stderr!r}")
    print(f"{source}: {len(cases)} complete outputs matched")


def graph_checks():
    source = "core/src/bend/lower.s"
    lower = OUT / ("lower" + EXT)
    run(S3, "native", source, "-o", lower)
    # SSA records from the previous Rust lowerer, before the LLVM writer.
    cases = [
        ("F %v0|VN 0|VNum 1", "%v0"),
        ("F %v0|F %a0|Mod 0 1",
         "rem %v1 %v0 %a0|lt %v2 %v1 0x0000000000000000|lt %v3 %a0 0x0000000000000000|"
         "sub %v4 0x8000000000000000 %a0|pick %v5 %v3 %v4 %a0|add %v6 %v1 %v5|"
         "pick %v7 %v2 %v6 %v1|%v7"),
        ("F %v0|B true|Not 1|And 1 2|If 3 1 2|If 4 0 0",
         "xor %v1 true true|and %v2 true %v1|bit %v3 %v2 true %v1|pick %v4 %v3 %v0 %v0|%v4"),
    ]
    for op in ("Add", "Sub", "Mul", "Div"):
        cases.append((f"F %v0|F %a0|{op} 0 1", f"{op.lower()} %v1 %v0 %a0|%v1"))
    for op in ("Lt", "Le", "Gt", "Ge", "NEq"):
        code = "eq" if op == "NEq" else op.lower()
        cases.append((f"F %v0|F %a0|{op} 0 1|If 2 1 0",
                      f"{code} %v1 %v0 %a0|pick %v2 %v1 %a0 %v0|%v2"))
    for graph, expected in cases:
        rows = graph.split("|")
        data = "\n".join([f"{len(rows)} {len(rows)-1}", *rows, ""]).encode()
        for cmd in [(S3, "run", source), (lower,)]:
            result = run(*cmd, stdin=data).stdout.decode().strip().splitlines()
            if [x.strip() for x in result] != expected.split("|"):
                raise SystemExit(f"Wrong SSA for {cmd} {graph}: {result}")
    for invalid in (b"1 0\nB false\n", b"3 2\nF %v0\nB true\nAdd 0 1\n",
                    b"3 2\nF %v0\nF %a0\nPow 0 1\n", b"2 1\nF %v0\nVN 99\n"):
        for cmd in [(S3, "run", source), (lower,)]:
            status = subprocess.run(cmd, cwd=ROOT, input=invalid, capture_output=True, timeout=15)
            if status.returncode != 2:
                raise SystemExit(f"Expected a rejected graph for {cmd} {invalid!r}")
    print(f"{len(cases)} expression graphs and four rejections matched in both modes")


def reference_checks(reference):
    programs = ["tools/llvm/" + x + ".s" for x in ("captures", "edge", "mixed", "fused")]
    programs += ["core/tests/bend/lanes_" + x + ".s" for x in ("num", "loop", "rem")]
    programs += ["tools/parity/lanes.s", "examples/triangle.s"]
    for program in programs:
        before, after = OUT / "before.ll", OUT / "after.ll"
        run(reference, "llvm", program, "-o", before)
        run(S3, "llvm", program, "-o", after)
        if before.read_bytes() != after.read_bytes():
            raise SystemExit(f"LLVM changed for {program}")
    print(f"{len(programs)} modules byte-identical to reference compiler")


def check(reference):
    OUT.mkdir(parents=True, exist_ok=True)
    graph_checks()
    if reference:
        reference_checks(reference)
    source = "core/src/bend/llvm.s"
    writer = OUT / ("writer" + EXT)
    run(S3, "native", source, "-o", writer)
    records = (b"s3_map_0 2 3\nmul %v1 %v0 %a0\nlt %v2 %v1 %a1\n"
               b"pick %v3 %v2 %v1 %a1\n%v3\n")
    expected = run(S3, "run", source, stdin=records).stdout
    if b"select i1" not in expected or run(writer, stdin=records).stdout != expected:
        raise SystemExit("Compiled and interpreted s LLVM writers disagree")
    print("Compiled and interpreted writers agree")
    compare("tools/llvm/captures.s", [(0, 1, 2), (1, 0.25, 9), (19, -0.75, 17), (2049, 5, 12)],
            [b"LLVM kernel", b"copy"])
    # Reciprocal distinguishes -0.0 from +0.0 even when both print as 0.
    compare("tools/llvm/edge.s", [(13, -2), (17, 0), (1025, 1.25)], [b"LLVM kernel"])
    compare("tools/llvm/mixed.s", [(1,), (4097,)], [b"LLVM kernel", b"native kernel"])
    compare("tools/llvm/fused.s", [(257,)], [b"LLVM kernel"])
    compare("examples/triangle.s", [()], [b"LLVM kernel"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, help="s3 binary from commit 18b344a")
    check(parser.parse_args().reference)
