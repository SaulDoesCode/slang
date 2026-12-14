"""Time alternating eval targets, including process startup, against a prior s3."""
import argparse
import os
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from time import perf_counter

ROOT = Path(__file__).resolve().parents[2]
S3 = ROOT / "target/release" / ("s3.exe" if os.name == "nt" else "s3")


def bench(previous, path, padding):
    # Whitespace isolates source lookup cost without adding executable words.
    pad = " " * padding
    path.write_text(f"0 x# {{x; //{pad}}} a` {{x: //{pad}}} b` "
                    "{a~ ~ b~ ~} ab$ 20000 ab. x~ >", encoding="utf8")
    samples = [[], []]
    for i in range(8):
        for j in [i % 2, 1 - i % 2]:
            start = perf_counter()
            out = check_output([(previous, S3)[j], "run", path], timeout=60)
            elapsed = 1000 * (perf_counter() - start)
            if out.strip() != b"0":
                raise SystemExit(f"Incorrect result {out!r}")
            samples[j].append(round(elapsed, 2))
    for name, times in zip(["previous", "current"], samples):
        print(f"{padding} padding bytes, {name} median {median(times):.2f} ms, runs {times}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", required=True, type=Path)
    args = parser.parse_args()
    with TemporaryDirectory() as tmp:
        for padding in (0, 8192):
            bench(args.reference.resolve(), Path(tmp) / "eval.s", padding)
