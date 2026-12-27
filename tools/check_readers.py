"""Exercise the Slang readers against independent Python fixtures."""
import gzip
import os
import subprocess
import tempfile
import zlib
from pathlib import Path

S3 = Path(os.environ.get("S3", Path(__file__).resolve().parents[1] / "target/release/s3")).resolve()


def run(code, ok=True):
    Path("test.s").write_text("std/archive.s. " + code + " {> } {drop {ERROR} >} if")
    result = subprocess.check_output([S3, "run", "test.s"], timeout=15).decode().strip()
    assert (result != "ERROR") == ok, (code, result[:80])
    return result


def read(blob, word, ok=True):
    Path("input.bin").write_bytes(blob)
    return run("{input.bin} 0 0 readbytes " + word, ok)


def streams():
    data = bytes(range(256)) * 300 + b"abc" * 30000
    for level, strategy in [(0, 0), (6, zlib.Z_FIXED), (9, 0)]:
        encoder = zlib.compressobj(level, wbits=-15, strategy=strategy)
        raw = encoder.compress(data) + encoder.flush()
        assert bytes.fromhex(read(raw, "inflatebytes")) == data
        read(raw[:-1], "inflatebytes", False)
        read(raw + b"x", "inflatebytes", False)
    for bad in [b"\x07", b"\x01\0\0\0\0", b"\x03\x02\x00", b"\x05"+bytes(20)]:
        read(bad, "inflatebytes", False)
    member = gzip.compress(data)
    assert bytes.fromhex(read(member + gzip.compress(b"!"), "gunzip")) == data + b"!"
    for i in (3, -8, -1):
        bad = bytearray(member)
        bad[i] ^= 128
        read(bad, "gunzip", False)
    read(gzip.compress(bytes(1 << 24)) + gzip.compress(b"x"), "gunzip", False)
    assert run("{Hello} gziptext gunzip astext") == "Hello"


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as root:
        os.chdir(root)
        streams()
        print("DEFLATE and gzip passed")
