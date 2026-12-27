"""Check nested runtime branches through the strict native compiler."""
import os
from pathlib import Path
from subprocess import check_call, check_output
from tempfile import TemporaryDirectory

s3 = Path(os.environ.get("S3", Path(__file__).resolve().parents[1] / "target/release/s3")).resolve()
with TemporaryDirectory() as folder:
    root = Path(folder)
    source = root / "round.s"
    source.write_text("""std/archive.s.
value <_
{~value~} gziptext gunzip astext >
zipnew zipcompress {entry} {~value~} ziptext zipbytes {entry} archiveget astext >
""")
    code, binary = root / "round.rs", root / "round"
    check_call([s3, "native", source, "--strict", "-o", code])
    check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", binary])
    for value in (b"Hi", b"slang " * 300 + b"done", b""):
        expected = check_output([s3, "run", source], input=value+b"\n")
        actual = check_output([binary], input=value+b"\n")
        assert expected == actual == (b"\n " + value) * 2, (expected[:80], actual[:80])
    print("strict native gzip and ZIP round trips passed")
