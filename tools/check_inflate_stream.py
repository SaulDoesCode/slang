"""Exercise Slang byte windows through the public CLI against Python zlib."""
import os
from pathlib import Path
from subprocess import check_output
from tempfile import TemporaryDirectory
import zlib

s3 = Path(os.environ.get("S3", "target/release/s3")).resolve()


def run(program):
    source = root / "read.s"
    source.write_text(program)
    return check_output([s3, "run", source], cwd=root, timeout=30).decode().split()


with TemporaryDirectory() as folder:
    root = Path(folder)
    raw = bytes(range(256))
    program = ["std/bytes.s.", "0 prior#"]
    for data in [b"", raw[:1], raw[1:127], b"", raw[127:]]:
        program.append(f"{{{data.hex()}}} prior~ crc32extend prior#")
    program += ["{sentinel} {} prior~ crc32extend >",
                "{ff} -1 crc32extend drop {bad} >? // {rejected} >! //",
                "{xy} 0 crc32extend drop {bad} >? // {rejected} >! //"]
    assert run("\n".join(program)) == ["sentinel", str(zlib.crc32(raw)), "rejected", "rejected"]
    print("CRC-32 continuation across empty and nonempty windows passed")
