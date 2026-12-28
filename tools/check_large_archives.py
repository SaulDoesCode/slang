"""Exercise large binary inputs and expansion limits with the real CLI."""
import gzip
import json
import os
import tempfile
import zipfile
import zlib
from pathlib import Path
from subprocess import check_output

S3 = Path(os.environ.get("S3", Path(__file__).resolve().parents[1] / "target/release/s3")).resolve()


def evaluate(code, ok=True):
    Path("test.s").write_text("std/archive.s. " + code + " {>} {drop {ERROR} >} if")
    output = check_output([S3, "run", "test.s"], timeout=90).decode().strip()
    assert (output != "ERROR") == ok, (code, output[:80])
    return output


with tempfile.TemporaryDirectory() as root:
    os.chdir(root)
    boundary = 1 << 24
    payload = bytes(range(256)) * 65536 + b"beyond"
    with zipfile.ZipFile("large.zip", "w") as archive:
        archive.writestr("big", payload)
        archive.writestr("small", b"ok")
    Path("large.gz").write_bytes(gzip.compress(payload, compresslevel=0))
    assert all(Path(f).stat().st_size > boundary for f in ["large.zip", "large.gz"])
    info = json.loads(evaluate("{large.zip} archivefile"))
    assert info["entries"][0]["size"] == len(payload)
    assert evaluate("{large.zip} {big} readmember crc32") == str(zlib.crc32(payload))
    assert evaluate("{large.zip} zipopen drop zipread crc32") == str(zlib.crc32(payload))
    assert evaluate("{large.zip} {small} readmember astext") == "ok"
    assert evaluate("{large.gz} gunzipfile 16777216 6 bytepart astext") == "beyond"
    evaluate("{large.zip} 16777216 archivefilelimit", False)
    evaluate("{large.gz} 16777216 gunzipfilelimit", False)
    with zipfile.ZipFile("compressed.zip", "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr("big", payload)
        archive.writestr("small", b"ok")
    Path("compressed.gz").write_bytes(gzip.compress(payload[:-6]) + gzip.compress(payload[-6:]))
    assert evaluate("{compressed.zip} {big} readmember bytelen") == str(len(payload))
    assert evaluate("{compressed.zip} zipopen drop 16777222 zipreadlimit crc32") == str(zlib.crc32(payload))
    evaluate("{compressed.zip} zipopen drop 16777221 zipreadlimit", False)
    for limit in ["0", "-1", "4294967296"]:
        evaluate("{compressed.gz} " + limit + " gunzipfilelimit", False)
    assert evaluate("{compressed.gz} 16777222 gunzipfilelimit bytelen") == str(len(payload))
    evaluate("{compressed.gz} 16777221 gunzipfilelimit", False)
    evaluate("{compressed.zip} {big} 16777222 readmemberlimit", False)
    assert evaluate("{compressed.zip} {small} 16777224 readmemberlimit astext") == "ok"
    print("ZIP and gzip passed for large input, expansion, slices, CRC and exact budgets")
