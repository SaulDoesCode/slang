"""Compare two release CLIs on identical Slang search and shared-commit workloads."""
import argparse
from pathlib import Path
from random import Random
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from time import perf_counter

ROOT = Path(__file__).resolve().parents[1]


def cases():
    rng = Random(9003)
    key = rng.randbytes(64)
    data = rng.randbytes(65536)
    for name, needle in [
        ("miss", key),
        ("late XOR hit", bytes(x ^ 42 for x in data[-101:-37])),
    ]:
        yield name, f"""std/bytes.s.
        {data.hex()} buf@ {needle.hex()} key@
        {{ {{~buf~}} {{~key~}} findxor pos@ }} probe$ 100 probe &&& pos~ >"""
    for name, records in [
        ("distinct", [rng.randbytes(500) for _ in range(100)]),
        ("repeated", [rng.randbytes(500)] * 100),
        ("zero padded", [bytes([i]) + bytes(499) for i in range(100)]),
    ]:
        rows = [f"{i:064x} {v.hex()} flatputb" for i, v in enumerate(records)]
        yield name, "\n".join(["std/flatsdb.s. flatdbshared", *rows,
            "flatdbcommit flatdbtxn flatcount flatdbsaved flatdbimage crc32 >"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--runs", type=int, default=5)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("runs must be positive")
    binaries = [args.baseline.resolve(), args.candidate.resolve()]
    with TemporaryDirectory() as tmp:
        source = Path(tmp) / "search.s"
        for name, code in cases():
            source.write_text(code, encoding="ascii")
            samples = [[], []]
            reference = None
            for turn in range(args.runs + 1):
                for i in (turn % 2, 1 - turn % 2):
                    start = perf_counter()
                    result = check_output([binaries[i], "run", source], cwd=ROOT / "core").strip()
                    elapsed = perf_counter() - start
                    if reference is None:
                        reference = result
                    if name in ("miss", "late XOR hit"):
                        expected = b"-1" if name == "miss" else b"65435"
                        if result != expected:
                            raise ValueError((name, expected, result))
                    elif len(result.split()) != 4 or result.split()[:2] != [b"1", b"100"]:
                        raise ValueError((name, result))
                    if result != reference:
                        raise ValueError((name, reference, result))
                    if turn:
                        samples[i].append(elapsed * 1000)
            before, after = map(median, samples)
            print(f"{name:14} {before:8.2f} ms  {after:8.2f} ms  {before/after:5.2f}x  {reference.decode()}", flush=True)


if __name__ == "__main__":
    main()
