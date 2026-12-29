"""Time the same graph through progressive parts of the Slang refiner."""
import os
from pathlib import Path
from statistics import median
from subprocess import check_call, check_output
from tempfile import TemporaryDirectory
from time import perf_counter

root = Path(__file__).resolve().parents[1]
cli = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
baseline = Path(os.environ.get("S3_BASELINE", cli)).resolve()
source = root / "examples/standalone-refine.s"
before = Path(os.environ.get("REFINE_BASELINE", source)).read_text()
after = source.read_text()


def graph(width, chain, distinct=False):
    count = 2048
    weights = [int(i % 1024 == 1023) if chain else i % 2 for i in range(count)]
    rows = ["refine", str(width), " ".join(["0"] * count), " ".join(map(str, weights))]
    for i in range(count):
        target = min(i + 1, i | 1023) if chain else 0
        if distinct and not chain:
            # Every column is a different permutation. All states with
            # equal parity still have the same projected successors.
            row = [(i + column) % count for column in range(width)]
            rows.append(" ".join(map(str, row)) + " ")
        elif distinct:
            row = [target, i] * (width // 2)
            rows.append(" ".join(map(str, row)) + " ")
        else:
            rows.append((str(target) + " ") * width)
    return ("\n".join(rows) + "\n").encode()


def variants(program):
    prefix = program.split("1048576 budget#")[0]
    yield "read", prefix + "cells~ >"
    yield "project", prefix + "1 initial# partition. 0 cursor# project. cursor~ >"
    yield "full", program


with TemporaryDirectory() as directory:
    folder = Path(directory)
    check_call([cli, "stages", "--refine", "-o", folder])
    for (label, old), (_, new) in zip(variants(before), variants(after)):
        images = []
        for i, (compiler, text) in enumerate([(baseline, old), (cli, new)]):
            path = folder / f"variant{i}.s"
            path.write_text(text)
            images.append(folder / f"image{i}")
            check_call([compiler, "standalone", "--loops", path, "-o", images[-1]])
        for width, chain, distinct in [(8, True, False), (8, True, True), (256, False, False), (256, False, True)]:
            data = graph(width, chain, distinct)
            expected = (check_output([folder / "walk-refine"], input=data) if label == "full"
                        else f"\n {2048 * width}".encode())
            samples = [[], []]
            for trial in range(10):
                for index in [trial % 2, 1 - trial % 2]:
                    start = perf_counter()
                    output = check_output([images[index]], input=data, timeout=5)
                    elapsed = (perf_counter() - start) * 1000
                    assert output == expected, (label, width, output[:40])
                    if trial:
                        samples[index].append(elapsed)
            layout = ("alternating" if chain else "distinct") if distinct else "repeated"
            print(f"{label} width {width} {layout} before {median(samples[0]):.3f} ms after {median(samples[1]):.3f} ms")

    # Separate the cost of indexed access from graph construction.
    # Each trial checks the final value, including the no-op writes on misses.
    for index, expected in [("0", 7), ("-1", 7 - 3_000_000), ("i~", 7)]:
        program = folder / "update.s"
        program.write_text("""{ i~ 3000000 == <-? //
  row INDEX x [l]
  x~ INDEX + =~ changed#
  changed~ row INDEX l=
  i; update.. } update$
7 row l 0 i# update. row 0 value [l] value~ >""".replace("INDEX", index))
        images = [folder / "old", folder / "new"]
        for compiler, image in zip([baseline, cli], images):
            check_call([compiler, "standalone", "--loops", program, "-o", image])
        samples = [[], []]
        for trial in range(16):
            for i in [trial % 2, 1 - trial % 2]:
                start = perf_counter()
                result = check_output([images[i]], timeout=5)
                elapsed = (perf_counter() - start) * 1000
                assert int(result) == expected, (index, result)
                if trial:
                    samples[i].append(elapsed)
        print(f"index {index} before {median(samples[0]):.3f} ms after {median(samples[1]):.3f} ms")
