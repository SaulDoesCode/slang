"""Exercise Slang byte windows through the public CLI against Python zlib."""
import gzip
import os
import struct
import zipfile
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

    def windows(opener, limit, digest=False):
        consume = ("{~chunk~} checksum~ crc32extend checksum#" if digest else "{~chunk~} >")
        return run(f"""std/archive.s.
0 checksum#
{{ inflatechunk {{chunk@}} {{ {{error}} > > 0 <-- }} if
  {{~chunk~}} {{}} same <-? //
  {consume}
  next.. }} next$
{{sentinel}} {opener} {limit} {'gzipstream' if opener == '{input.gz}' else 'zipstream'}
{{drop > next. {{end ~checksum~}} >}} {{ {{error}} > > }} if
""")

    def whole(opener, limit):
        word = "gzipstream" if opener == "{input.gz}" else "zipstream"
        return run(f"""std/archive.s.
{{sentinel}} {opener} {limit} {word} {{drop inflateall}} when
{{crc32 >}} {{drop {{failure}} >}} if
""")

    # Exercise all three sources for a match, including the split at a
    # checkpoint and overlapping repetitions from the newest window.
    assert run("""std/inflate.s.
{01020304} inflate.history@ 4 inflate.kept#
{05060708} inflate.out@ 4 inflate.usedOut#
{ inflate.kept~ inflate.usedOut~ add inflate.back~ sub inflate.from#
  inflate.copy. {~inflate.piece~} > } copy$
2 inflate.known# 7 inflate.back# copy.
4 inflate.known# 5 inflate.back# copy.
3 inflate.known# 3 inflate.back# copy.
""") == ["0203", "04050607", "060708"]

    gz = root / "input.gz"
    payload = b"window boundaries" * 3800
    # All optional gzip fields and a header CRC. Empty members must
    # never masquerade as the end of the concatenation.
    header = b"\x1f\x8b\x08\x1e" + bytes(6) + b"\x02\x00abname\0note\0"
    member = header + struct.pack("<H", zlib.crc32(header) % 65536)
    member += encode(payload, 6) + struct.pack("<II", zlib.crc32(payload), len(payload))
    combined = gzip.compress(b"") + member + gzip.compress(b"") + gzip.compress(b"end")
    gz.write_bytes(combined)
    size = len(payload) + 3
    assert whole("{input.gz}", size) == ["sentinel", str(zlib.crc32(payload + b"end"))]
    assert whole("{input.gz}", size-1) == ["sentinel", "failure"]
    got = windows("{input.gz}", size)
    assert got[0] == "sentinel" and got[-2] == "end", got[-3:]
    assert bytes.fromhex("".join(got[1:-2])) == payload + b"end"
    assert "error" in windows("{input.gz}", size - 1)
    for damaged in (combined[:-1], combined + b"x", member[:-4] + bytes(4)):
        gz.write_bytes(damaged)
        assert "error" in windows("{input.gz}", size)
    for pos in (len(header), -8):
        damaged = bytearray(member)
        damaged[pos] ^= 1
        gz.write_bytes(damaged)
        assert "error" in windows("{input.gz}", size)

    archive = root / "input.zip"
    with zipfile.ZipFile(archive, "w") as output:
        output.writestr("stored", payload)
        output.writestr("compressed", payload, zipfile.ZIP_DEFLATED)
    for name in ("stored", "compressed"):
        opener = "{input.zip} zipopen drop {" + name + "} zipseek drop"
        assert whole(opener, len(payload)) == ["sentinel", str(zlib.crc32(payload))]
        assert windows(opener, len(payload), True) == ["sentinel", "end", str(zlib.crc32(payload))]
        assert "error" in windows(opener, len(payload)-1, True)
    damaged = bytearray(archive.read_bytes())
    damaged[30 + len("stored")] ^= 1
    archive.write_bytes(damaged)
    assert "error" in windows("{input.zip} zipopen drop", size, True)
    assert whole("{input.zip} zipopen drop", size) == ["sentinel", "failure"]
    gz.write_bytes(gzip.compress(b""))
    assert whole("{input.gz}", 0) == ["sentinel", "0"]
    print("ZIP and concatenated gzip, header flags, CRCs, sizes and empty members passed")

    if os.environ.get("LARGE"):
        from time import perf_counter
        data = raw * (17 * 4096)
        gz.write_bytes(gzip.compress(data, compresslevel=0))
        with zipfile.ZipFile(archive, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=0) as output:
            output.writestr("large", data)
        for path, opener in [(archive, "{input.zip} zipopen drop"), (gz, "{input.gz}")]:
            assert path.stat().st_size > 16 * 1024**2
            assert whole(opener, len(data)) == ["sentinel", str(zlib.crc32(data))]
            start = perf_counter()
            assert windows(opener, len(data), True) == ["sentinel", "end", str(zlib.crc32(data))]
            print(path.suffix, "17 MiB including launch and second CRC", round((perf_counter()-start)*1000, 2), "ms")

        # Exercise >16 MiB expanded output with actual dynamic Huffman
        # matches as well as large compressed input made of stored blocks.
        gz.write_bytes(gzip.compress(data, compresslevel=6))
        start = perf_counter()
        assert windows("{input.gz}", len(data), True) == ["sentinel", "end", str(zlib.crc32(data))]
        print("dynamic gzip 17 MiB including launch and second CRC", round((perf_counter()-start)*1000, 2), "ms")
