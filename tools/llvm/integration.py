"""Exercise the linked executable, including copy-on-write and mixed backends."""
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


def check():
    OUT.mkdir(parents=True, exist_ok=True)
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
    check()
