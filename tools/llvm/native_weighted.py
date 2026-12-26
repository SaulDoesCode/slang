"""Compare native signed state pairs with walk.s and independent byte packing."""
import os
from pathlib import Path
from random import Random
from statistics import median
from time import perf_counter
from struct import pack
from subprocess import check_output, run

from native_unit import EMPTY, OUT, S3, WALK, compare_staged
from walk_bytes import assemble


def measure(directory, stage, data, expected):
    # Include process startup and pipe traffic, alternate the order,
    # and check all output outside the timed region.
    programs = [stage]
    legacy = Path(directory).resolve() / "walk"
    if legacy.is_file():
        programs.insert(0, legacy)
    samples = {path: [] for path in programs}
    for _ in range(9):
        for path in programs:
            start = perf_counter()
            actual = check_output([path], input=data, env=EMPTY)
            samples[path].append((perf_counter() - start) * 1000)
            assert actual == expected
        programs.reverse()
    for path, times in samples.items():
        print(f"{path.name} 32768 states median {median(times):.3f} ms")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    run([S3, "stages", "--weighted", "-o", OUT], check=True, env=EMPTY)
    stage = OUT / "walk-weighted"
    binary = stage.read_bytes()
    for name in ("fields", "unit_cells"):
        assert assemble(name, True) in binary

    rng = Random(32)
    cases = states = 0
    for width in range(1, 257):
        n = {1: 32768, 32: 1025, 256: 4097}.get(width, width)
        pairs = [(0, 0), (-2147483648, 2147483647), (2147483647, -2147483648),
                 (-1, 0), (0, 1), (255, -256)]
        while len(pairs) < n:
            pairs.append((rng.randrange(-2**31, 2**31), rng.randrange(-2**31, 2**31)))
        pairs = pairs[:n]
        flags = [int(x != 0 or y != 0) for x, y in pairs]
        lines = ["weighted", str(width)]
        for column in (flags, *zip(*pairs)):
            lines.append(" ".join(map(str, column)))
        data = ("\n".join(lines) + "\n").encode()
        words = [str(width)]
        words.extend(pack("<H", i | flag << 15).hex() for i, flag in enumerate(flags))
        words.extend(pack("<ii", *pair).hex() for pair in pairs)
        expected = ("\n " + "\n ".join(words)).encode()
        actual = check_output([stage], input=data, env=EMPTY)
        assert actual == expected, (width, n)
        assert actual == check_output([S3, "run", WALK], input=data), (width, n)
        if n == 32768 and (directory := os.getenv("WALK_STAGES")):
            measure(directory, stage, data, expected)
        states += n
        cases += 1

    prefix = b"weighted\n2\n1\n"
    for offset in range(11):
        data = prefix + b" " * (4095 - len(prefix) - offset) + b"-2147483648\r\n+00017"
        assert check_output([stage], input=data, env=EMPTY) == check_output([S3, "run", WALK], input=data)
        cases += 1
    invalid = [b"", b"+", b"-", b"1 2", b"2147483648", b"-2147483649", b"4294967296",
               b"9" * 8192, b"--1", b"-+1", b"1.5", b"0xff", b"1e3", b"1\xff"]
    bad = [b"unit\n1\n0\n0\n0", b"weighted\n1\n1 0\n1\n0 1", prefix]
    for value in invalid:
        bad.extend([prefix + value + b"\n0\n", prefix + b"0\n" + value + b"\n"])
    for data in bad:
        result = run([stage], input=data, capture_output=True, env=EMPTY)
        assert result.returncode == 2 and not result.stdout, data[:64]
    print(f"{len(binary)} bytes, {states} pairs, {cases} full comparisons, {len(bad)} rejected")
    if directory := os.getenv("WALK_STAGES"):
        compare_staged(stage, directory, "byte-score", b"\n 2 -4")
        compare_staged(stage, directory, "byte-rating", b"\n 14")


if __name__ == "__main__":
    main()
