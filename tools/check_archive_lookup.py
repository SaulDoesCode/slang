"""Verify that cursor-backed public lookup validates every member."""
import io
import json
import os
from pathlib import Path
from subprocess import check_call, check_output, run
import tarfile
from tempfile import TemporaryDirectory
import zipfile
import zlib

cli = Path(os.environ.get("S3", "target/release/s3")).resolve()
payload = bytes(range(256)) * 600
name = 'café/a"b'


def evaluate(words, *, extended=False):
    source.write_text("std/archive.s. {sentinel} " + words +
                      " {result@ {ok} {~result~}} {drop {error}} if archive.extended~ >")
    out = check_output([cli, "run", source], cwd=folder, timeout=30).decode().strip()
    assert out.startswith("sentinel ") and out.endswith(" " + str(int(extended))), (words, out[:120])
    return out[9:-2]


with TemporaryDirectory() as temp:
    folder = Path(temp)
    source = folder / "test.s"
    path = folder / "input"
    def compile_reader(stem, action):
        program = folder / (stem + ".s")
        code = folder / (stem + ".rs")
        binary = folder / stem
        program.write_text("std/archive.s. path <_ {~path~} " + action + " {> 1 <--} if")
        check_call([cli, "native", "--strict", program, "-o", code], cwd=folder, timeout=180)
        check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", binary])
        return binary

    strict = os.environ.get("STRICT")
    if strict:
        native = compile_reader("lookup", "{" + name + "} readmember {crc32 >}")
        inspect = compile_reader("inspect", "archivefile {>}")
    for kind in ["zip", "tar"]:
        records = [(name, payload), ("empty", b""), ("last", b"tail")]
        if kind == "zip":
            with zipfile.ZipFile(path, "w") as z:
                for key, value in records:
                    z.writestr(key, value, zipfile.ZIP_DEFLATED if key == name else zipfile.ZIP_STORED)
        else:
            with tarfile.open(path, "w", format=tarfile.USTAR_FORMAT) as tar:
                for key, value in records:
                    header = tarfile.TarInfo(key)
                    header.size = len(value)
                    tar.addfile(header, io.BytesIO(value))
        original = path.read_bytes()
        if strict:
            output = check_output([native], input=b"input\n", cwd=folder, timeout=20)
            assert int(output) == zlib.crc32(payload), (kind, output[:100])
        info = json.loads(evaluate("{input} archivefile")[3:])
        if strict:
            assert json.loads(check_output([inspect], input=b"input\n", cwd=folder, timeout=20)) == info
        assert info["format"] == kind
        assert [(e["name"], e["size"]) for e in info["entries"]] == [(k, len(v)) for k, v in records]
        for key, value in records:
            words = "{input} {" + key + "} readmember {crc32} when"
            assert evaluate(words) == f"ok {zlib.crc32(value)}"
        assert evaluate("{input} {missing} readmember") == "error"
        assert evaluate("{input} 0 archivefilelimit") == "error"
        assert evaluate("{input} " + str(len(original)-1) + " archivefilelimit") == "error"
        for budget in ["-1", "bogus", "4611686018427387904"]:
            assert evaluate("{input} " + budget + " archivefilelimit", extended=True) == "error"
        assert json.loads(evaluate("{input} 4294967296 archivefilelimit", extended=True)[3:]) == info
        # A nested whole-file read must leave the selected cursor in place.
        active = "{input} " + kind + "open drop {input} {last} readmember {drop " + kind + "next} when"
        assert evaluate(active, extended=True) == "ok empty"
        if kind == "zip":
            assert evaluate("{input} {empty} 153603 readmemberlimit") == "error"
            assert evaluate("{input} {empty} 153604 readmemberlimit {bytelen} when") == "ok 0"
            positions = [original.index(b"tail")]
        else:
            positions = [original.index(b"tail")+5, len(original)-1, 512+len(payload)+10]
        for position in positions:
            damaged = bytearray(original)
            damaged[position] ^= 1
            path.write_bytes(damaged)
            assert evaluate("{input} {" + name + "} readmember") == "error"
            assert evaluate("{input} archivefile") == "error"
            if strict:
                for binary in [native, inspect]:
                    result = run([binary], input=b"input\n", cwd=folder, capture_output=True, timeout=20)
                    assert result.returncode == 1 and result.stdout.strip(), (kind, result)
    print("Slang ZIP and tar lookup, names, empty members, skipped corruption and limits passed")
