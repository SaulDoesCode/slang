"""Exercise the Slang readers against independent Python fixtures."""
import io
import json
import tarfile
import zipfile
import gzip
import os
import subprocess
import tempfile
import zlib
from pathlib import Path

S3 = Path(os.environ.get("S3", Path(__file__).resolve().parents[1] / "target/release/s3")).resolve()


def run(code, ok=True):
    Path("test.s").write_text("std/archive.s. std/path.s. " + code + " {> } {drop {ERROR} >} if")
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


def archives():
    class Stream(io.BytesIO):
        def seek(self, *args):
            raise io.UnsupportedOperation

    payload = b"abc" * 1000
    name = "dir/café.txt"
    buf = Stream()
    with zipfile.ZipFile(buf, "w") as z:
        z.comment = b"Zip comment"
        z.mkdir("dir/")
        z.writestr(name, payload, zipfile.ZIP_DEFLATED)
        z.writestr("empty", b"")
    zipped = buf.getvalue()
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w") as t:
        folder = tarfile.TarInfo("dir/")
        folder.type = tarfile.DIRTYPE
        t.addfile(folder)
        f = tarfile.TarInfo(name)
        f.size = len(payload)
        t.addfile(f, io.BytesIO(payload))
        t.addfile(tarfile.TarInfo("empty"))
    tar = buf.getvalue()
    for blob, kind in [(zipped, "zip"), (tar, "tar"), (gzip.compress(tar), "tar.gz")]:
        info = json.loads(read(blob, "archiveinfo"))
        assert info["format"] == kind
        folder, file, empty = info["entries"]
        assert folder["directory"] and file["name"] == name and file["size"] == len(payload)
        assert file["method"] == ("deflate" if kind == "zip" else "store")
        assert empty["size"] == 0
        assert run("{input.bin} {" + name + "} readmember") == payload.hex()
        assert json.loads(run("{input.bin} archivefile")) == info
        read(blob, "{missing} archiveget", False)
        read(blob[:len(blob)//8], "archiveinfo", False)
    for blob, pos in [(tar, 10), (zipped, zipped.index(b"PK\x07\x08")+4),
                      (zipped, zipped.index(b"PK\x01\x02")+16)]:
        bad = bytearray(blob)
        bad[pos] ^= 1
        read(bad, "archiveinfo", False)
    for path in ["../x", "/root", "ok/sub", "x\\\\y"]:
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w") as z:
            z.writestr("ok", payload)
            z.writestr(path, b"")
        read(buf.getvalue(), "{ok} archiveget", False)
    for fmt in ("zip", "tar", "tgz"):
        prefix = "zip" if fmt == "zip" else "tar"
        assert run(prefix + "new {a} {Hello} " + prefix + "text " + fmt +
                   "bytes {a} archiveget astext") == "Hello"


def paths():
    for case, expected in [
        ("{/a//b/.././c} pathclean", "/a/c"),
        ("{a/b} {../c} pathjoin", "a/c"),
        ("{a/b} {/c} pathjoin", "/c"),
        ("{/a/b} {/a/c/d} pathrelative", "../c/d"),
        ("{a/b} pathparent", "a"),
        ("{../../a/../b} pathclean", "../../b"),
        ("{/../../a//./} pathclean", "/a"),
        ("{../a} {../b} pathrelative", "../b"),
        ("{a} {a} pathrelative", "."),
        ("{safe} {yes/when} pathjoin", "safe/yes/when"),
        ("{.profile} pathstem", ".profile"),
        ("{.profile} pathext", ""),
        ("{a.b.c} pathstem", "a.b"),
        ("{keep} {a.b.c} pathext", "keep c"),
        ("{a/b.txt} pathbase", "b.txt"),
        ("{a/b.txt} pathstem", "b"),
        ("{a/b.txt} pathext", "txt"),
        ("{a/é.txt} {a/?.txt} pathmatch", "1"),
        ("{a/b/c.txt} {a/*.txt} pathmatch", "0"),
        ("{a/b.c} {a/?.c} pathmatch", "1"),
        ("{a/é/ab} {a/**/a*b} pathmatch", "1"),
        ("{a/b} {a/**/b} pathmatch", "1"),
        ("{a/b} {a/??} pathmatch", "0"),
        ("{/a} {**} pathmatch", "0"),
    ]:
        assert run(case) == expected, case
    run("{a} {/tmp} pathrelative", False)
    run("{../a} {b} pathrelative", False)
    run("{" + "é" * 2049 + "} pathclean", False)
    Path("assets/sub").mkdir(parents=True)
    for name in ["a.txt", "sub/two words.txt", "sub/skip.bin"]:
        Path("assets", name).touch()
    if os.name == "posix":
        Path("assets/sub/loop").symlink_to("..")
        Path("assets/link.txt").symlink_to("a.txt")
        run("{assets/sub/loop} {**} walkfiles", False)
    assert json.loads(run("{assets} {**/*.txt} walkfiles")) == ["a.txt", "sub/two words.txt"]
    assert json.loads(run("{assets} {*.txt} walkfiles")) == ["a.txt"]
    run("{absent} {**} walkfiles", False)
    Path("empty").mkdir()
    assert run("{empty} {**} walkfiles") == "[]"
    if os.name == "posix":
        for name in ["yes", 'q"uote', "a\\nb"]:
            Path("empty", name).touch()
        assert json.loads(run("{empty} {**} walkfiles")) == ["a\\nb", 'q"uote', "yes"]


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as root:
        os.chdir(root)
        streams()
        archives()
        paths()
        print("DEFLATE and gzip, ZIP, tar, tar.gz, paths and walks passed")
