"""Compare specialization decisions and whole-process times with a previous s3."""
import argparse
import json
from pathlib import Path
from statistics import median
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
S3 = ROOT / "target/release/s3"


def program(count, depth):
    def script(i):
        return " ".join(f"{i + 3} {'+-*'[(i + j) % 3]} =~" for j in range(depth))

    rows = ["args 0 count [l]", "{" + script(0) + "} action`"]
    for i in range(1, count):
        rows.append("{{" + script(i) + "} action`} " + f"opt{i}$ argc~ {i+2} == opt{i}.? //")
    return "\n".join(rows) + """
{n~ xs l} fill$ count~ fill &&&
{{~action~} ~} apply$
args 1 rounds [l]
{⟪xs…⟫ apply.. ⨝ xs into} once$ rounds~ once.
xs 1 item [l] item~ >
"""


def run(*args):
    return subprocess.run(args, cwd=ROOT, check=True, stdout=subprocess.PIPE, timeout=180).stdout


def measure(folder, reference, count, depth):
    src = folder / "choices.s"
    src.write_text(program(count, depth), encoding="utf8")
    print(f"arms={count}, operations per arm={depth}")
    bins = [folder / "previous", folder / "current"]
    for binary, compiler in zip(bins, [reference, S3]):
        start = time.perf_counter()
        report = json.loads(run(compiler, "native", "--strict", "--report", src, "-o", binary))
        print(binary.name, report["rust_kernels"], "kernels,", report["rust_maps"],
              "generic maps,", binary.stat().st_size, "bytes, build",
              round(time.perf_counter() - start, 3), "s")
        if report["rust_kernels"]:
            ir = folder / "choices.ll"
            obj = folder / "choices.o"
            run(compiler, "llvm", "--strict", src, "-o", ir)
            run(sys.executable, "cli/src/llvm.py", ir, obj)
            print("LLVM text bytes", run("size", obj).splitlines()[1].split()[0].decode())
    # Select the last arm starting with addition. Keep results finite.
    for size, rounds in [(8, 200), (4096, 50)]:
        args = [str(size), str(rounds)] + ["alt"] * (3 * ((count - 1) // 3))
        samples = [[], []]
        expected = run(bins[0], *args)
        for i in range(8):
            for k in (i % 2, 1 - i % 2):
                start = time.perf_counter_ns()
                result = run(bins[k], *args)
                samples[k].append((time.perf_counter_ns() - start) / 1e6)
                if result != expected:
                    raise SystemExit(f"Different samples for {args}: {result!r} vs {expected!r}")
        print(size, "elements,", rounds, "rounds, median ms (previous, current)",
              *(round(median(group), 3) for group in samples))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", required=True, type=Path)
    reference = parser.parse_args().reference.resolve()
    with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
        for count, depth in [(5, 1), (8, 1), (6, 2), (7, 2)]:
            measure(Path(tmp), reference, count, depth)
