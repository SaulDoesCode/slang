"""Compare the same graph through the Slang program and production stage."""
import os
import random
from pathlib import Path
from subprocess import check_call, check_output
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
source = root / "examples/standalone-refine.s"
rng = random.Random(723)


def lines(values):
    return ("\n".join(map(str, values)) + "\n").encode()


def compare(weights, edges):
    width = len(edges[0])
    columns = [" ".join(map(str, column)) for column in zip(*weights)]
    rows = [" ".join(map(str, row)) for row in edges]
    request = lines(["refine", width, *columns, *rows])
    data = lines([width, len(weights), *(v for pair, row in zip(weights, edges) for v in (*pair, *row))])
    expected = check_output([stage], input=request, timeout=5)
    actual = check_output([s3, "run", source], input=data, timeout=15)
    assert actual == expected, (weights, edges, actual, expected)


with TemporaryDirectory() as directory:
    folder = Path(directory)
    stage = folder / "walk-refine"
    check_call([s3, "stages", "--refine", "-o", folder])
    compare([(0, 0)], [[0]])
    compare([(-2147483648, 2147483647), (0, 0), (0, 0)], [[2], [0], [1]])
    compare([(0, 0), (0, 0), (-1, 1)], [[1, 2], [2, 0], [2, 2]])
    for width in (1, 2, 31, 256):
        compare([(7, int(i % 8 == 7)) for i in range(16)],
                [[min(i + 1, i | 7)] * width for i in range(16)])
    for width in (1, 2, 5, 8):
        compare([(rng.choice([-32, 32]), rng.randrange(3)) for _ in range(32)],
                [[rng.randrange(32) for _ in range(width)] for _ in range(32)])
    print("Signed weights, bucket collisions, ordered edges and recursive classes agree")
