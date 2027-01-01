"""Differential and end-to-end checks for the freestanding partitioner."""
import os
from pathlib import Path
from random import Random
from statistics import median
from time import perf_counter
from subprocess import check_output, run
from tempfile import TemporaryDirectory

from bench_compact import source, verify
from native_unit import EMPTY, ROOT, S3, WALK

OUT = ROOT / "target/native-refine"
STAGE = Path(os.getenv("SLANG_LAYOUTS", OUT)).resolve() / "walk-refine"


def request(left, right, rows):
    lines = ["refine", str(len(rows[0]))]
    lines.extend(" ".join(map(str, col)) for col in (left, right))
    lines.extend(" ".join(map(str, row)) + " " for row in rows)
    return ("\n".join(lines) + "\n").encode()


def compare(data):
    result = check_output([STAGE], input=data, env=EMPTY)
    assert result == check_output([S3, "run", WALK], input=data)
    return result


def staged(directory):
    with TemporaryDirectory(dir=OUT) as tmp:
        root = Path(tmp)
        for name in ("scan", "elf", "walk-plan", "walk-unit", "walk-weighted"):
            (root / name).symlink_to(Path(directory).resolve() / name)
        src, seed, image = (root / name for name in ("trie.s", "seed", "image"))
        src.write_text(source())
        run([S3, "standalone", src, "-o", seed], check=True, env=EMPTY)
        (root / "native").symlink_to(STAGE)
        probe = root / "walk-refine"
        probe.write_text('#!/bin/sh\ncd "${0%/*}" || exit 1\n: >called\nexec ./native\n')
        probe.chmod(0o755)
        command = [S3, "standalone", "--stages", root, src, "-o", image]
        run(command, check=True, env=EMPTY)
        assert (root / "called").exists() and seed.read_bytes() == image.read_bytes()
        verify(image, 6, False, distinct=False)
        # Force an illegal merge. The compiler must preserve the complete table.
        probe.write_text("#!/bin/sh\n/bin/cat >/dev/null\nprintf '" + "\\n 0" * 993 + "'\n")
        run(command, check=True, env=EMPTY)
        verify(image, 993, False, distinct=False)
        print("Staged invocation confirmed, 6 verified rows, 993 after invalid merge")


def benchmark():
    left = [int(i % 8 == 7) for i in range(512)]
    data = request(left, [0] * 512, [[min(i + 1, i | 7)] * 16 for i in range(512)])
    expected = compare(data)
    commands = {"native": [STAGE], "interpreter": [S3, "run", WALK]}
    if legacy := os.getenv("LEGACY_WALK"):
        commands["hosted"] = [Path(legacy).resolve()]
    times = {key: [] for key in commands}
    order = list(commands)
    for trial in range(10):
        for key in order:
            start = perf_counter()
            output = check_output(commands[key], input=data, env=EMPTY)
            elapsed = perf_counter() - start
            assert output == expected
            if trial:
                times[key].append(elapsed)
        order = order[1:] + order[:1]
    for key, samples in times.items():
        print(f"{key} median {median(samples)*1000:.3f} ms")


def compare_stages(baseline):
    """Alternate processes, including launch and I/O, after one warmup."""
    for name, count, width, period in [
        ("uniform", 4096, 64, 1),
        ("split", 512, 16, 8),
        ("distinct", 32768, 1, 32768),
    ]:
        left = list(range(count)) if period == count else [
            int((i + 1) % period == 0) for i in range(count)
        ]
        rows = [[min(i + 1, i | (period - 1))] * width for i in range(count)]
        data = request(left, [0] * count, rows)
        expected = b"".join(f"\n {i % period}".encode() for i in range(count))
        times = [[], []]
        programs = [baseline, STAGE]
        for trial in range(32):
            for index in [trial % 2, 1 - trial % 2]:
                start = perf_counter()
                output = check_output([programs[index]], input=data, env=EMPTY)
                elapsed = perf_counter() - start
                assert output == expected, (name, index)
                if trial:
                    times[index].append(elapsed * 1000)
        print(f"{name} median ms, old {median(times[0]):.3f}, new {median(times[1]):.3f}")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    if "SLANG_LAYOUTS" not in os.environ:
        run([S3, "stages", "--refine", "-o", OUT], check=True, env=EMPTY)
    if baseline := os.getenv("REFINE_BASELINE"):
        compare_stages(Path(baseline).resolve())
    rng = Random(301)
    for width in range(1, 257):
        rows = []
        for _ in range(6):
            targets = [2 * rng.randrange(6) for _ in range(width)]
            for _ in range(2):
                rows.append([t + rng.randrange(2) for t in targets])
        compare(request([0, 0, -1, -1] * 3, [0] * 10 + [3, 3], rows))
    print("Matched Slang for widths 1 through 256", flush=True)

    # Two identical chains. After 64 changing passes the 1,048,576-cell
    # budget is spent. Raw successors separate the chains, even at equal depth.
    n = 2048
    left = [int(i % 1024 == 1023) for i in range(n)]
    rows = [[i if left[i] else i + 1] * 8 for i in range(n)]
    ids = compare(request(left, [0] * n, rows))
    assert list(map(int, ids.split())) == list(range(n))
    print("Matched exact-row fallback after 64 splits", flush=True)

    n = 32768
    data = request([0] * n, [0] * n, [[i] * 16 for i in range(n)])
    assert check_output([STAGE], input=data, env=EMPTY) == b"\n 0" * n
    print("Verified 524,288 cells at 32,768 states")
    if directory := os.getenv("WALK_STAGES"):
        staged(directory)
    benchmark()


if __name__ == "__main__":
    main()
