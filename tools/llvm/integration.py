"""Exercise the linked executable, including copy-on-write and mixed backends."""
import argparse
import json
import os
import platform
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[2]
EXT = ".exe" if os.name == "nt" else ""
S3 = ROOT / "target/release" / ("s3" + EXT)
OUT = ROOT / "target/llvm/linked"
STAGES = OUT / "stages"


def run(*args, stdin=b"", trace=False):
    env = dict(os.environ)
    if trace:
        env["S_FORKS"] = "1"
    result = subprocess.run(args, cwd=ROOT, env=env, input=stdin, capture_output=True, timeout=180)
    if result.returncode:
        raise SystemExit(f"{args} failed\n{result.stderr.decode()}")
    return result


def build_report(backend, source, output, mode):
    stages = ["--stages", STAGES] if backend == "llvm" else []
    strict = ["--strict"] if backend == mode else []
    result = run(S3, backend, "--report", *stages, *strict, source, "-o", output)
    report = json.loads(result.stdout)
    if (report["schema"] != "s3.backend.v1" or not report["accepted"]
            or report["requested"] != backend or report["mode"] != mode
            or report["strict"] != bool(strict)):
        raise SystemExit(f"Unexpected backend for {source}: {report}")
    for key, kind in [("llvm_kernels", "llvm"), ("rust_kernels", "rust_kernel"), ("rust_maps", "rust_map")]:
        if report[key] != sum(site["backend"] == kind for site in report["maps"]):
            raise SystemExit(f"Inconsistent map counts for {source}: {report}")
    return report


def compare(source, cases, markers, *, single_map=False, mode="llvm"):
    host = OUT / (Path(source).stem + EXT)
    native = OUT / (Path(source).stem + "-native" + EXT)
    build_report("native", source, native, "native")
    expected = "native" if mode == "generic" else mode
    report = build_report("llvm", source, host, expected)
    if mode == "generic" and (len(report["maps"]) != 1 or report["rust_maps"] != 1
                              or not report["maps"][0]["fallback"]):
        raise SystemExit(f"Expected one unsplit Rust map for {source}: {report}")
    if mode == "native" and report["maps"]:
        raise SystemExit(f"Expected scalar code for {source}: {report}")
    for case in cases:
        args = [str(x) for x in case]
        expected = run(S3, "run", source, *args).stdout
        linked = run(host, *args, trace=True)
        rust = run(native, *args, trace=single_map)
        if single_map:
            for output in [linked, rust]:
                if output.stderr.count(b"s-fork\t") != 1:
                    raise SystemExit(f"Expected one dispatch for {source} {args}: {output.stderr!r}")
        if linked.stdout != expected or rust.stdout != expected:
            raise SystemExit(f"Output mismatch for {source} {args}")
        for marker in markers:
            if marker not in linked.stderr:
                raise SystemExit(f"Missing {marker!r} for {source} {args}: {linked.stderr!r}")
    print(f"{source}: {len(cases)} complete outputs matched")


def scan_checks():
    source = "core/src/bend/scan.s"
    inputs = [
        ("", []),
        (" \r\n\t ", []),
        ("a", ["a"]),
        (" pre{α {b c}}next'🎵' ⟨a b⟩~\nend", ["pre{α {b c}}", "next'🎵'", "⟨a b⟩~", "end"]),
        ("{x}{}'x y'z", ["{x}", "{}", "'x y'", "z"]),
        ("⟨名 字⟩#\ta~\r\n{~i~\n{x}}", ["⟨名 字⟩#", "a~", "{~i~\n{x}}"]),
    ]
    for text, words in inputs:
        expected = []
        cursor = 0
        for word in words:
            start = text.index(word, cursor)
            cursor = start + len(word)
            expected.append((start, cursor))
        data = (" ".join(str(ord(c)) for c in text) + "\n").encode()
        for cmd in [(S3, "run", source), (STAGES / ("scan" + EXT),)]:
            rows = run(*cmd, stdin=data).stdout.splitlines()
            if [tuple(map(int, line.split())) for line in rows if line.strip()] != expected:
                raise SystemExit(f"Wrong token spans for {cmd} {text!r}: {rows}")
    # Both directions exceed a typical pipe buffer. Exercise the decoder
    # and the resulting executable as well as the scanner in isolation.
    plain = OUT / "plain.s"
    plain.write_text("0 // " * 6000 + "4 ⟨é name⟩#\n⟨é name⟩~ > '🎵' > {α {β}} >\n", encoding="utf8")
    host = OUT / ("plain" + EXT)
    run(S3, "llvm", "--stages", STAGES, plain, "-o", host)
    if run(host).stdout != run(S3, "run", plain).stdout:
        raise SystemExit("Compiled Unicode source differs from interpreter")
    for text in ["abc {bad", "abc 'bad", "⟨bad"]:
        source_file = OUT / "invalid.s"
        source_file.write_text(text, encoding="utf8")
        errors = []
        for flags in [[], ["--stages", STAGES]]:
            result = subprocess.run([S3, "llvm", *flags, source_file, "-o", OUT / "invalid.ll"],
                                    cwd=ROOT, capture_output=True, timeout=10)
            if result.returncode != 2 or b"unclosed" not in result.stderr:
                raise SystemExit(f"Missing syntax error: {result}")
            errors.append(result.stderr.splitlines()[-1])
        if errors[0] != errors[1]:
            raise SystemExit(f"Different syntax errors: {errors}")
    print("Unicode spans, adjacent literals and three unclosed delimiters passed")


def walk_checks():
    # The last row starts just below the stop bit, then exactly on it.
    for mode, count, width in [("unit", 128, 256), ("unit", 129, 256), ("weighted", 3, 3)]:
        stride = 0 if mode == "unit" and (count - 1) * width < 32768 else width
        mask = [int(i > 0) for i in range(count)]
        lines = [mode, str(width), " ".join(map(str, mask))]
        expected = [str(stride)]
        for i, bit in enumerate(mask):
            word = (i if stride else i * width) | (bit << 15)
            expected.append(word.to_bytes(2, "little").hex())
        if mode == "weighted":
            lines.extend(["0 -2147483648 1", "0 2147483647 -1"])
            expected.extend(["0000000000000000", "00000080ffffff7f", "01000000ffffffff"])
        data = ("\n".join(lines) + "\n").encode()
        for cmd in [(S3, "run", "core/src/bend/walk.s"), (STAGES / ("walk" + EXT),)]:
            if run(*cmd, stdin=data).stdout.decode().split() != expected:
                raise SystemExit(f"Incorrect {mode} layout for {count} states using {cmd}")

    # Reverse-numbered chains require processing parents out of input order.
    # The largest case also exercises the stage pipes past a buffer boundary.
    for count, used in [(1, set()), (128, set(range(256))), (32768, {0, 255})]:
        classes = {b: i for i, b in enumerate(sorted(used), int(len(used) < 256))}
        flags = " ".join(str(int(b in used)) for b in range(256))
        parents = [0] + [i + 1 if i + 1 < count else 0 for i in range(1, count)]
        stops = [int(i % 3 == 0) for i in range(count)]
        # Two copies of the same label exercise first-entry precedence.
        rows = [[] for _ in range(count)]
        if used:
            rows[0] = [(b, b % count) for b in sorted(used)]
            rows[-1] = [(max(used), count - 1), (max(used), 0)]
        sparse = [str(len(row)) + "".join(f" {b} {target}" for b, target in row) for row in rows]
        data = "\n".join([flags, " ".join(map(str, parents)), " ".join(map(str, stops)), *sparse, ""]).encode()
        width = len(used) + int(len(used) < 256)
        order = [0, *range(count - 1, 0, -1)]
        expected = [classes.get(b, 0) for b in range(256)] + [width] + order
        dense = [None] * count
        for i in order:
            row = dense[parents[i]].copy() if i else [0] * width
            for b, target in reversed(rows[i]):
                row[classes[b]] = target
            dense[i] = row
        cells = [(v | stops[v] << 15).to_bytes(2, "little").hex().encode()
                 for row in dense for v in row]
        for cmd in [(S3, "run", "core/src/bend/walk.s"), (STAGES / ("walk" + EXT),)]:
            fields = run(*cmd, stdin=data).stdout.split()
            if list(map(int, fields[:len(expected)])) != expected or fields[len(expected):] != cells:
                raise SystemExit(f"Incorrect byte table for {count} states using {cmd}")


def standalone_checks():
    walk_checks()
    # Exercise every octet (including leading zeros) in little-endian immediates.
    for i in range(0, 256, 4):
        expected = bytes(range(i, i + 4))
        immediate = int.from_bytes(expected, "little")
        row = f"1\nleaf {immediate} 0\n".encode()
        for command in [(S3, "run", "core/src/bend/elf.s"), (STAGES / ("elf" + EXT),)]:
            image = bytes.fromhex(run(*command, stdin=row).stdout.decode())
            if image[120:125] != b"\xbf" + expected:
                raise SystemExit(f"Incorrect mov edi immediate at byte {i} in {command}")
    sums = "examples/standalone-sum.s"
    choice = "examples/standalone-choice.s"
    extra = ("examples/standalone-pair.s", "examples/standalone-fraction.s", "examples/standalone-dyadic.s",
             "examples/standalone-selector.s", "examples/standalone-lanes.s",
             "examples/standalone-decisions.s", "examples/standalone-independent.s",
             "examples/standalone-float-guard.s", "examples/standalone-real.s", "examples/standalone-ordered.s", "examples/standalone-balance.s",
             "examples/standalone-divergent.s")
    for source in ("examples/standalone-loop.s", "tools/llvm/lane-correlated.s", sums,
                   "examples/standalone-score.s", "examples/standalone-clock.s", "examples/standalone-elapsed.s", choice, *extra,
                   "examples/byte-walk.s", "examples/byte-count.s", "examples/byte-score.s",
                   "examples/byte-rating.s", "examples/laws.s", "examples/guarded-law.s", "examples/law-call.s"):
        local = OUT / "embedded-elf"
        compiled = OUT / ("compiled-" + Path(source).stem)
        run(S3, "standalone", source, "-o", local)
        run(S3, "standalone", "--stages", STAGES, source, "-o", compiled)
        if local.read_bytes() != compiled.read_bytes():
            raise SystemExit(f"ELF stages disagree on {source}")
    print("Embedded and bootstrapped stages emitted identical numeric loops, sums and byte scans")
    if platform.system() == "Linux" and platform.machine() == "x86_64":
        checker = OUT / "decimal-check"
        run("rustc", "--edition=2021", "-O", "tools/llvm/decimal-check.rs", "-o", checker)
        run(checker, OUT / "compiled-standalone-real")
        print("Shortest decimal kernel matched 50,000 binary64 inputs")
        # Save both optimized IR and assembly alongside executable comparisons.
        rust = OUT / "odd_sum"
        run("rustc", "-O", "--emit=link,asm,llvm-ir", "--out-dir", OUT, "tools/parity/odd_sum.rs")
        native, linked = OUT / "sum-native", OUT / "sum-llvm"
        build_report("native", sums, native, "native")
        build_report("llvm", sums, linked, "llvm")
        for n in (0, 1, 2, 17, 257):
            args = ["x"] * n
            expected = run(S3, "run", sums, *args).stdout
            for exe in (OUT / "compiled-standalone-sum", rust, native, linked):
                if run(exe, *args).stdout != expected:
                    raise SystemExit(f"Odd sum mismatch for {exe} at {n}")
        print("Odd sums matched across interpreter, native, LLVM, standalone and optimized Rust")
        build_report("native", choice, OUT / "choice-native", "native")
        build_report("llvm", choice, OUT / "choice-llvm", "llvm")
        for n in (0, 1, 2, 3, 4, 17, 257):
            args = ["x"] * n
            score = n * n - 7
            expected = f"\n {score * 3 if score >= 2 else score + 3}".encode()
            if run(S3, "run", choice, *args).stdout != expected:
                raise SystemExit(f"Incorrect machine choice at {n}")
            for name in ("compiled-standalone-choice", "choice-native", "choice-llvm"):
                if run(OUT / name, *args).stdout != expected:
                    raise SystemExit(f"Incorrect predicted script in {name} at {n}")
        print("Reduction-driven script choices matched on both sides of the threshold")
        for source in extra:
            stem = Path(source).stem
            native, llvm = OUT / (stem + "-native"), OUT / (stem + "-llvm")
            build_report("native", source, native, "native")
            build_report("llvm", source, llvm, "llvm")
            for n in (0, 1, 2, 3, 4, 5, 6, 7, 128, 257):
                args = ["x"] * n
                expected = run(S3, "run", source, *args).stdout
                for exe in (native, llvm, OUT / ("compiled-" + stem)):
                    if run(exe, *args).stdout != expected:
                        raise SystemExit(f"Incorrect result in {exe} at {n}")
            print(f"{stem} matched across machine, native, LLVM and standalone")


def nested_checks():
    for name in ["named-map", "predict-map", "lane-choice"]:
        run(S3, "llvm", "--stages", STAGES, f"tools/llvm/{name}.s", "-o", OUT / f"{name}.ll")
        if (OUT / "named-map.ll").read_bytes() != (OUT / f"{name}.ll").read_bytes():
            raise SystemExit(f"{name} arithmetic differs from named functions")
    # Seven interpolations selected together must lower like two direct calls.
    for name in ("named-correlated", "correlated-map", "lane-correlated"):
        run(S3, "llvm", "--strict", "--stages", STAGES, f"tools/llvm/{name}.s", "-o", OUT / f"{name}.ll")
    direct = (OUT / "named-correlated.ll").read_bytes()
    if direct.count(b"define void @s3_map_") != 2 or direct != (OUT / "correlated-map.ll").read_bytes():
        raise SystemExit("Shared script guard changed the two named loops")
    if direct != (OUT / "lane-correlated.ll").read_bytes():
        raise SystemExit("Map captures lost their shared selector")
    # An invalid candidate has a diagnostic only when selected.
    src = OUT / "selected-error.s"
    src.write_text("{⟨é a⟩#} source` {{'bad} source`} bad$ argc~ 1 == bad.? //\n"
                   "{{~source~} ~} exec$ 4 exec.. {good} >\n", encoding="utf8")
    binary = OUT / ("selected-error" + EXT)
    run(S3, "llvm", "--stages", STAGES, src, "-o", binary)
    if run(binary).stdout != run(S3, "run", src).stdout:
        raise SystemExit("An unselected invalid script changed the good path")
    for cmd in [[S3, "run", src, "bad"], [binary, "bad"]]:
        result = subprocess.run(cmd, cwd=ROOT, capture_output=True, timeout=10)
        if result.returncode == 0 or b"parse: unclosed '" not in result.stderr or b"good" in result.stdout:
            raise SystemExit(f"Wrong selected script diagnostic: {result}")
    # A real scanner with a logging wrapper proves the nested body took this
    # path once even though two definitions and multiple calls share it.
    if os.name != "posix":
        return
    import tempfile
    import shlex
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        tmp = Path(tmp)
        for name in ("blocks", "lower", "writer"):
            (tmp / name).symlink_to(STAGES / name)
        log = tmp / "inputs"
        wrapper = tmp / "scan"
        wrapper.write_text(f"#!/bin/sh\ntee -a {shlex.quote(str(log))} | {shlex.quote(str(STAGES / 'scan'))}\n")
        wrapper.chmod(0o755)
        body = "4 ⟨é name⟩# ⟨é name⟩~ >"
        src = tmp / "nested.s"
        src.write_text(f"{{{body}}} a$ {{{body}}} b$ a. b. a.\n" +
                       (ROOT / "tools/parity/lanes.s").read_text(encoding="utf8"), encoding="utf8")
        run(S3, "llvm", "--stages", tmp, src, "-o", tmp / "nested.ll")
        decoded = ["".join(chr(int(x)) for x in row.split()) for row in log.read_text().splitlines()]
        if decoded.count(body) != 1:
            raise SystemExit("Nested scanner failed to reuse the shared body")
        # A failure during a definition must not turn into a runtime parse error.
        wrapper.write_text(f"#!/bin/sh\nif test -f {shlex.quote(str(tmp / 'seen'))}; then exit 9; fi\n"
                           f"touch {shlex.quote(str(tmp / 'seen'))}\nexec {shlex.quote(str(STAGES / 'scan'))}\n")
        bad = subprocess.run([S3, "llvm", "--stages", tmp, src, "-o", tmp / "bad.ll"],
                             cwd=ROOT, capture_output=True, timeout=30)
        if bad.returncode != 2 or b"scan failed" not in bad.stderr or (tmp / "bad.ll").exists():
            raise SystemExit(f"Nested scan failure was swallowed: {bad.stderr!r}")
    print("Shared nested body scanned once and failed child process detected")


def block_checks():
    source = "core/src/bend/blocks.s"
    compiled = STAGES / ("blocks" + EXT)
    # Row numbers exclude the length header. Repeated calls get fresh scopes.
    cases = [
        ("Leaf F %v0|Call 4|Call 4|Done 0|Bind 7|Read 7|Apply VN 1|Return",
         "F %v0|VN 0|VN 1|2"),
        ("Leaf F %v0|Bind 12|Leaf B true|Then|Leaf F %a0|Bind 12|Read 12|"
         "Else|Read 12|Merge 1|Read 12|Apply Add 2|Done 0",
         "F %v0|B true|F %a0|If 1 2 0|Add 3 0|4"),
        ("Leaf B true|Then|Leaf F %a0|Leaf F %a1|Else|Leaf F %a2|Leaf F %a3|"
         "Merge 2|Bind 9|Bind 8|Read 8|Read 9|Apply Sub 2|Done 0",
         "B true|F %a0|F %a1|F %a2|F %a3|If 0 1 3|If 0 2 4|Sub 5 6|7"),
        ("Leaf B false|Then|Leaf B true|Then|Leaf F %a0|Else|Leaf F %a1|"
         "Merge 1|Else|Leaf F %v0|Merge 1|Done 0",
         "B false|B true|F %a0|F %a1|If 1 2 3|F %v0|If 0 4 5|6"),
        ("Leaf F %v0|Bind 5|Leaf F %a0|Call 6|Read 5|Done 1|Bind 5|Read 5|Return",
         "F %v0|F %a0|0"),
    ]
    invalid = [
        "Read 77|Done 0",
        "Leaf F %v0|Bind 7|Call 4|Done 0|Read 7|Return",
        "Leaf B true|Then|Leaf F %v0|Bind 1|Else|Read 1|Merge 0|Done 0",
        "Call 0",
        "Apply Add 2|Done 0",
    ]
    for tape, expected in cases + [(tape, None) for tape in invalid]:
        lines = tape.split("|")
        data = "\n".join([str(len(lines)), *lines, ""]).encode()
        for cmd in [(S3, "run", source), (compiled,)]:
            output = subprocess.run(cmd, cwd=ROOT, input=data, capture_output=True, timeout=15)
            if expected is None:
                if output.returncode != 2:
                    raise SystemExit(f"Expected block rejection for {cmd} {tape}")
            elif output.returncode or [x.strip() for x in output.stdout.decode().strip().splitlines()] != expected.split("|"):
                raise SystemExit(f"Wrong graph for {cmd} {tape}: {output}")
    print(f"{len(cases)} block tapes and {len(invalid)} rejections matched in both modes")


def graph_checks():
    source = "core/src/bend/lower.s"
    lower = STAGES / ("lower" + EXT)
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
        run(S3, "llvm", "--stages", STAGES, program, "-o", before)
        run(S3, "llvm", program, "-o", after)
        if before.read_bytes() != after.read_bytes():
            raise SystemExit(f"LLVM changed for {program}")
        if reference:
            run(reference, "llvm", program, "-o", before)
            if before.read_bytes() != after.read_bytes():
                raise SystemExit(f"Reference compiler differs for {program}")
    print(f"{len(programs)} modules byte-identical through compiled and embedded stages")


def compiled_pipeline():
    """Feed the parity kernel through all three standalone s executables."""
    tape = b"""10
Leaf F %v0
Bind 0
Read 0
Leaf F 0x4000000000000000
Apply Mul 2
Leaf F 0x3FF0000000000000
Apply Add 2
Leaf F 0x4008000000000000
Apply Div 2
Done 0
"""
    # The Rust host normally supplies the two headers between stages.
    def stage(name, data):
        return run(STAGES / (name + EXT), stdin=data).stdout

    def rows(data):
        return [line.strip() for line in data.splitlines() if line.strip()]

    graph = rows(stage("blocks", tape))
    root = graph.pop()
    graph_data = b"\n".join([str(len(graph)).encode() + b" " + root, *graph, b""])
    records = rows(stage("lower", graph_data))
    header = f"s3_map_0 0 {len(records) - 1}".encode()
    ir = stage("writer", b"\n".join([header, *records, b""])) + b"\n"
    module = OUT / "parity.ll"
    run(S3, "llvm", "tools/parity/lanes.s", "-o", module)
    if ir != module.read_bytes():
        raise SystemExit("Standalone s pipeline differs from the embedded stages")
    print("Compiled s stages reproduced the full parity module")


def check(reference):
    OUT.mkdir(parents=True, exist_ok=True)
    run(S3, "stages", "-o", STAGES)
    scan_checks()
    standalone_checks()
    nested_checks()
    block_checks()
    graph_checks()
    reference_checks(reference)
    source = "core/src/bend/llvm.s"
    writer = STAGES / ("writer" + EXT)
    records = (b"s3_map_0 2 3\nmul %v1 %v0 %a0\nlt %v2 %v1 %a1\n"
               b"pick %v3 %v2 %v1 %a1\n%v3\n")
    expected = run(S3, "run", source, stdin=records).stdout
    if b"select i1" not in expected or run(writer, stdin=records).stdout != expected:
        raise SystemExit("Compiled and interpreted s LLVM writers disagree")
    print("Compiled and interpreted writers agree")
    compiled_pipeline()
    compare("tools/llvm/captures.s", [(0, 1, 2), (1, 0.25, 9), (19, -0.75, 17), (2049, 5, 12)],
            [b"LLVM kernel", b"copy"])
    # Reciprocal distinguishes -0.0 from +0.0 even when both print as 0.
    compare("tools/llvm/edge.s", [(13, -2), (17, 0), (1025, 1.25)], [b"LLVM kernel"])
    compare("tools/llvm/mixed.s", [(1,), (4097,)], [b"LLVM kernel", b"native kernel"], mode="mixed")
    compare("tools/llvm/fused.s", [(257,)], [b"LLVM kernel"])
    compare("tools/parity/invariant.s", [(17, 9, 0.5, -2), (65, 3, 2, 1)], [b"LLVM kernel"])
    compare("tools/llvm/predict.s", [(7,), (7, "scale"), (-7,), (-7, "scale")], [], mode="native")
    compare("tools/llvm/correlated.s", [(), ("flip",)], [], mode="native")
    compare("tools/llvm/lane-correlated.s", [(), ("flip",)], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/unit-rem.s", [()], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/correlated-map.s", [(), ("flip",)], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/predict-map.s", [(), ("scale",)], [b"LLVM kernel"])
    compare("tools/llvm/shared-prefix.s", [(7,), (-2, "scale"), (0.25,)], [], mode="native")
    for name in ["named-map", "lane-choice"]:
        compare(f"tools/llvm/{name}.s", [(), ("scale",)], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/lane-local.s", [()], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/lane-capture.s", [(0, 2), (1, 0.5, "add"), (19, -2), (2049, -3.5, "add")],
            [b"LLVM kernel"], single_map=True)
    pair_cases = [(1,), (1, "scale"), (-1,), (-1, "scale")]
    for name in ["named-pair", "lane-pair"]:
        compare(f"tools/llvm/{name}.s", pair_cases, [b"LLVM kernel"], single_map=True)
    if (OUT / "lane-pair.ll").read_bytes() != (OUT / "named-pair.ll").read_bytes():
        raise SystemExit("Two fixed choices differ from named kernels")
    limit_cases = [(a, b, *flags) for a in (1, -1) for b in (1, -1)
                   for flags in [(), ("scale",)]]
    compare("tools/llvm/lane-limit.s", limit_cases, [], mode="generic")
    compare("tools/llvm/lane-alias.s", limit_cases, [b"LLVM kernel"], single_map=True)
    if (OUT / "lane-alias.ll").read_bytes() != (OUT / "named-pair.ll").read_bytes():
        raise SystemExit("Equivalent script paths differ from named kernels")
    compare("tools/llvm/lane-overlap.s", pair_cases, [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/lane-repeated.s", [(), ("scale",)], [b"LLVM kernel"], single_map=True)
    for name in ["lane-param", "lane-double"]:
        compare(f"tools/llvm/{name}.s", [(), ("change",)], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/named-param.s", [(3,), (5,)], [b"LLVM kernel"], single_map=True)
    if (OUT / "lane-param.ll").read_bytes() != (OUT / "named-param.ll").read_bytes():
        raise SystemExit("Selected coefficient differs from a direct numeric argument")
    compare("tools/llvm/lane-affine.s", limit_cases, [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/lane-fraction.s", [(-3,), (-3, "change")], [b"LLVM kernel"], single_map=True)
    word_cases = [(), ("change",)]
    compare("tools/llvm/lane-word.s", word_cases, [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/lane-words.s", limit_cases, [b"LLVM kernel"], single_map=True)
    for name, count in [("lane-word-many", 3), ("lane-word-four", 4)]:
        compare(f"tools/llvm/{name}.s", [("arg",) * i for i in range(count + 1)],
                [b"LLVM kernel"], single_map=True)
        if (OUT / (name + ".ll")).read_bytes() != (OUT / "named-param.ll").read_bytes():
            raise SystemExit(f"{name} differs from direct numeric gain")
    compare("tools/llvm/lane-script-many.s", [(), ("a",), ("a", "b")],
            [b"LLVM kernel"], single_map=True)
    script_ir = (OUT / "lane-script-many.ll").read_bytes()
    if script_ir.count(b"define void") != 1 or b"double %a1" not in script_ir:
        raise SystemExit("Expected one shared loop with gain and offset")
    compare("tools/llvm/lane-word-text.s", word_cases, [], mode="generic")
    for word, reference_name in [("lane-word", "named-param"), ("lane-words", "lane-affine")]:
        if (OUT / (word + ".ll")).read_bytes() != (OUT / (reference_name + ".ll")).read_bytes():
            raise SystemExit(f"{word} differs from {reference_name}")
    compare("tools/llvm/control.s", [()], [b"LLVM kernel"], single_map=True)
    compare("tools/llvm/control-match.s", [(x,) for x in ("quiet", "normal", "loud", "other")],
            [], mode="native")
    compare("examples/triangle.s", [()], [b"LLVM kernel"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, help="prior s3 binary with the LLVM command")
    check(parser.parse_args().reference)
