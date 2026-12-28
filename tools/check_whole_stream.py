"""Exercise the public Slang readers on independent compressed files."""
import gzip
import os
from pathlib import Path
from subprocess import check_call, run
from tempfile import TemporaryDirectory
import zipfile
import zlib

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()

with TemporaryDirectory() as directory:
    folder = Path(directory)
    for kind in ["zip", "gzip"]:
        script = folder / "read.s"
        word = "zipopen {drop zipread} when" if kind == "zip" else "gunzipfile"
        script.write_text("std/" + kind + ".s. path <_ {~path~} " + word +
                          " {crc32 >} {> 1 <--} if")
        commands = [[s3, "run", script]]
        if os.environ.get("STRICT"):
            code = folder / "reader.rs"
            image = folder / kind
            check_call([s3, "native", "--strict", script, "-o", code], cwd=folder, timeout=180)
            check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", image])
            commands.append([image])

        for payload in [b"", b"abc", bytes(range(256)) * 600]:
            path = folder / "data"
            if kind == "zip":
                with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
                    z.writestr("sample", payload)
            else:
                path.write_bytes(gzip.compress(payload[:7]) + gzip.compress(payload[7:]))
            for bad in [False, True]:
                if bad:
                    data = bytearray(path.read_bytes())
                    if kind == "gzip":
                        data[-8] ^= 1
                    else:
                        data[14] ^= 1
                        data[data.index(b"PK\x01\x02") + 16] ^= 1
                    path.write_bytes(data)
                for cmd in commands:
                    result = run(cmd, cwd=folder, input=b"data\n", capture_output=True, timeout=30)
                    expected = "bad-crc" if bad else str(zlib.crc32(payload))
                    assert (result.returncode, result.stdout.strip()) == (int(bad), expected.encode()), (
                        kind, cmd, len(payload), result.returncode, result.stdout[:100], result.stderr[:100])
        print(kind, "empty, short, multiple windows and bad CRC passed", flush=True)
