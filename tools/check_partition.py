"""Compare ordinary Slang grouping with stable first occurrence IDs."""
import os
from pathlib import Path
from random import Random
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
source = root / "examples/standalone-partition.s"
rng = Random(731)


def compare(rows, buckets):
    text = [str(len(rows[0])), " ".join(map(str, buckets))]
    text.extend(" ".join(map(str, row)) for row in rows)
    data = ("\n".join(text) + "\n").encode()
    first = {}
    expected = [first.setdefault((bucket, row), i) for i, (bucket, row) in enumerate(zip(buckets, rows))]
    for cmd in ([s3, "run", source], [image]):
        result = list(map(int, check_output(cmd, input=data, timeout=5).split()))
        assert result == expected, (cmd, rows, result, expected)


with TemporaryDirectory() as directory:
    image = Path(directory) / "partition"
    build = [s3, "standalone", "--i32-input"]
    check_call(build + [source, "-o", image])
    for width in [1, 2, 3, 16, 255, 256]:
        keys = [(0,) * (width - 1) + (n,) for n in [-2147483648, -1, 0, 1, 2147483647]]
        rows = keys + rng.choices(keys, k=27) + keys
        compare(rows, [0] * len(rows))
        compare(rows, [row[-1] % 3 for row in rows])
    compare([(1, 2)], [0])
    compare([(1, 2)] * 35, [0] * 35)
    bad = Path(directory) / "bad.s"
    for before, after in [
        ("r_siblings n~ l=", "r_siblings 0 l="),
        ("lookupgroup..", "{surprise} > lookupgroup.."),
        ("-1 latest@", "1 latest@"),
        ("heads {~bucket~} previous", "heads 0 previous"),
    ]:
        bad.write_text(source.read_text().replace(before, after))
        assert run(build + [bad, "-o", image], capture_output=True).returncode != 0, after
    print("Signed rows, ordered collisions, repeated keys and invalid chain mutations passed")
