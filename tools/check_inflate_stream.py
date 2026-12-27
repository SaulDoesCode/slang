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

    def raw_stream(blob, maximum):
        (root / "raw").write_bytes(blob)
        return run(f"""std/inflate.s.
{{ inflate.pullBlock {{>}} {{ {{error}} > > 0 <-- }} if
  inflate.done~ 1 == <-? //
  next.. }} next$
{{raw}} 0 {len(blob)} {maximum} inflate.open
next.
{{end ~inflate.at~ ~inflate.written~ ~inflate.crc~}} >
""")

    def encode(data, level, strategy=zlib.Z_DEFAULT_STRATEGY):
        writer = zlib.compressobj(level, wbits=-15, strategy=strategy)
        return writer.compress(data) + writer.flush()

    for level, data, kind in [
        (0, raw * 300, 0),
        (6, b"A" * 66000 + raw * 4, 1),
        (6, raw * 300 + b"end", 2),
    ]:
        encoded = encode(data, level, zlib.Z_FIXED if kind == 1 else zlib.Z_DEFAULT_STRATEGY)
        assert (encoded[0] >> 1) & 3 == kind
        got = raw_stream(encoded, len(data))
        assert got[-4:] == ["end", str(len(encoded)), str(len(data)), str(zlib.crc32(data))], got[-4:]
        assert bytes.fromhex("".join(got[:-4])) == data
        assert "error" in raw_stream(encoded, len(data) - 1)
        assert "error" in raw_stream(encoded[:-1], len(data))
    for blob in [b"", b"\x07", b"\x01\x01\x00\xff\xff", b"\x05\x00\x00\x00\x00", b"\x03\x02\x00"]:
        assert "error" in raw_stream(blob, 4096), blob
    print("Stored, fixed and dynamic DEFLATE, budgets, distances and truncation passed")
