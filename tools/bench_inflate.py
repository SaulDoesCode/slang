"""Time the Slang decoder in isolation and check the full gzip output."""
import gzip
import os
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from time import perf_counter
import zlib

s3 = Path(os.environ.get("S3", "target/release/s3")).resolve()
decoder = Path(os.environ.get("INFLATE", "core/std/inflate.s")).read_text()
# Supply the tested definitions before gzip.s loads the embedded library.
# The guard in inflate.s keeps this run on a single version of the decoder.
symbols = """
{zero.bits} 0 8192 65536 inflate.open
inflate.fixed
{ inflate.literal inflate.symbol~ 256 eq 1 <--! // } sample$
8192 sample &&&
inflate.at~ >
"""
history = """
{} 32768 padbytes inflate.history@
{} 4096 padbytes inflate.out@
32768 inflate.kept# 4096 inflate.usedOut#
256 inflate.known# 256 inflate.back# 36608 inflate.from#
{ inflate.copy. } sample$
8192 sample &&&
{~inflate.piece~} bytelen >
"""
if " } inflate.copy$" not in decoder:
    history = history.replace("inflate.copy.",
        "{~inflate.history~~inflate.out~} inflate.from~ inflate.known~ bytepart inflate.piece@")
# Move a 256-byte match so the first half comes from history.
crossing = history.replace("256 inflate.back# 36608", "4224 inflate.back# 32640")
checksum = """
{} 32768 padbytes block@ 0 checksum#
{ {~block~} checksum~ crc32extend checksum# } sample$
128 sample &&&
checksum~ >
"""
hex_roundtrip = """
{} 32768 padbytes block@ 0 total#
{ {~block~} astext asbytes {~block~} differ 1 <--? //
  total~ 32768 add total# } sample$
128 sample &&&
total~ >
"""
stream = """
std/gzip.s.
0 checksum#
{ inflatechunk {buffer@} {> 1 <--} if
  {~buffer~} {} same <-? //
  {~buffer~} checksum~ crc32extend checksum# next.. } next$
{input.gz} 4194304 gzipstream {drop next. checksum~ >} {> 1 <--} if
"""

with TemporaryDirectory() as directory:
    root = Path(directory)
    (root / "zero.bits").write_bytes(bytes(8192))
    data = bytes(range(256)) * 16384
    (root / "input.gz").write_bytes(gzip.compress(data, compresslevel=6, mtime=0))
    for name, body, expected in [("8192 fixed symbols", symbols, 7168),
                                 ("8192 local matches", history, 256),
                                 ("8192 crossing matches", crossing, 256),
                                 ("4 MiB incremental CRC", checksum, zlib.crc32(bytes(len(data)))),
                                 ("4 MiB hex round trip", hex_roundtrip, len(data)),
                                 ("4 MiB dynamic gzip", stream, zlib.crc32(data))]:
        path = root / "sample.s"
        path.write_text(decoder + "\n" + body)
        samples = []
        for _ in range(5):
            start = perf_counter()
            output = check_output([s3, "run", path], cwd=root, timeout=30)
            samples.append((perf_counter() - start) * 1000)
            assert int(output) == expected, (output, expected)
        print(f"{name} median {median(samples):.2f} ms")
