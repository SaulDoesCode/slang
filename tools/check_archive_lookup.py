"""Verify that cursor-backed public lookup validates every member."""
import gzip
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
    def write_entries(kind, records):
        if kind == "zip":
            with zipfile.ZipFile(path, "w") as z:
                for key, value in records:
                    z.writestr(key, value, zipfile.ZIP_DEFLATED)
        else:
            fmt = tarfile.PAX_FORMAT if kind == "pax" else tarfile.USTAR_FORMAT
            with tarfile.open(path, "w", format=fmt) as tar:
                for key, value in records:
                    header = tarfile.TarInfo(key)
                    if key.endswith("/"):
                        header.type = tarfile.DIRTYPE
                    if kind == "pax":
                        header.pax_headers = {"mtime": "123.5", "path": key}
                    header.size = len(value)
                    tar.addfile(header, io.BytesIO(value))

    for kind in ["zip", "tar", "pax"]:
        for first in [True, False]:
            directory = ("café/", b"")
            child = (name, b"child")
            write_entries(kind, [directory, child] if first else [child, directory])
            info = json.loads(evaluate("{input} archivefile")[3:])
            assert info == json.loads(evaluate("{input} 4294967296 archivefilelimit", extended=True)[3:])
            assert info["entries"][int(not first)]["directory"]
            assert evaluate("{input} {café} readmember") == "error"
            assert evaluate("{input} {" + name + "} readmember") == "ok " + b"child".hex()
            if strict:
                assert json.loads(check_output([inspect], input=b"input\n", cwd=folder)) == info
                assert int(check_output([native], input=b"input\n", cwd=folder)) == zlib.crc32(b"child")
        for a, b in [("file", "file/"), ("file", "file/sub/"), ("file/sub/", "file")]:
            write_entries(kind, [(a, b""), (b, b"")])
            assert evaluate("{input} archivefile") == "error"
        write_entries(kind, [("bad/", b"x")])
        assert evaluate("{input} archivefile") == "error"

    long_name = "books/" + "測" * 80 + "=1"
    write_entries("pax", [(long_name, b"one"), ("next", b"two")])
    original = path.read_bytes()
    assert evaluate("{input} {" + long_name + "} readmember") == "ok 6f6e65"
    assert evaluate("{input} {next} readmember") == "ok 74776f"
    for offset in [512, original.index(b"path="), original.index(b"=1\n") + 2, 1023]:
        damaged = bytearray(original)
        damaged[offset] = ord("!")
        path.write_bytes(damaged)
        assert evaluate("{input} archivefile") == "error"
    path.write_bytes(original[:1024] + bytes(1024))
    assert evaluate("{input} archivefile") == "error"
    # Split in a PAX header, in the data and in the zero tail. An
    # empty gzip member must not terminate the logical tar stream.
    write_entries("pax", [("books/", b""), (long_name, payload), ("later", b"end")])
    plain = path.read_bytes()
    cuts = [0, 37, 37, 901, 70313, len(plain) - 131, len(plain)]
    packed = b"".join(gzip.compress(plain[a:b]) for a, b in zip(cuts, cuts[1:]))
    path.write_bytes(packed)
    info = json.loads(evaluate("{input} archivefile")[3:])
    assert info == json.loads(evaluate("{input} 4294967296 archivefilelimit", extended=True)[3:])
    assert info["format"] == "tar.gz"
    if strict:
        assert json.loads(check_output([inspect], input=b"input\n", cwd=folder)) == info
    assert evaluate("{input} {later} readmember") == "ok 656e64"
    lookup = "{input} {" + long_name + "} readmember"
    assert evaluate(lookup + " {crc32} when") == f"ok {zlib.crc32(payload)}"
    assert evaluate("{input} {later} " + str(len(plain)-1) + " readmemberlimit") == "error"
    for bad in [packed[:-5], packed[:-8] + bytes(8), gzip.compress(plain[:-1]),
                gzip.compress(plain[:-1] + b"!")]:
        path.write_bytes(bad)
        assert evaluate("{input} {later} readmember") == "error"
    print("Concatenated gzip windows, skipped data, expansion budget and final trailer passed")
    print("Slang directory ordering, conflicts, UTF-8 PAX paths and malformed headers passed")
    print("Slang ZIP and tar lookup, names, empty members, skipped corruption and limits passed")
