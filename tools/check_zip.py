"""Cross-check Slang ZIP output with the Python standard library."""
from pathlib import Path
import os
from subprocess import check_output, run
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZIP_STORED

ROOT = Path(__file__).resolve().parents[1]
S3 = Path(os.environ.get("S3", ROOT / "target/release/s3")).resolve()


def check(root):
    raw = bytes(range(256)) * 257
    (root / "input.bin").write_bytes(raw)
    text = "Café at dawn"
    expected = {"data/測試.bin": raw, "empty": b"", "info.txt": text.encode()}
    program = root / "bundle.s"
    program.write_text("""std/zip.s.
zipnew
{data/測試.bin} {input.bin} zipfile
{empty} {} zipadd
{info.txt} {Café at dawn} ziptext
{test.zip} zipsave {zipcount >} {ziperror > 1 <--} if
""")
    cmd = [S3, "run", program]
    assert check_output(cmd, cwd=root) == b"\n 3"
    path = root / "test.zip"
    with ZipFile(path) as archive:
        assert archive.testzip() is None
        assert archive.namelist() == list(expected)
        for name, data in expected.items():
            assert archive.read(name) == data
            assert archive.getinfo(name).compress_type == ZIP_STORED
    before = path.read_bytes()
    (root / "input.bin").write_bytes(b"different")
    collision = run(cmd, cwd=root, capture_output=True)
    assert collision.returncode == 1 and path.read_bytes() == before
    path.unlink()
    (root / "input.bin").write_bytes(raw)
    assert check_output(cmd, cwd=root) == b"\n 3" and path.read_bytes() == before
    for edit in ("{../bad} {} zipadd", "{x} {missing} zipfile", "{x} abc zipadd"):
        program.write_text("std/zip.s. zipnew " + edit + " {bad.zip} zipsave 1 <--?")
        assert run(cmd, cwd=root).returncode == 0 and not (root / "bad.zip").exists()
    print("ZIP checks passed for binary data, UTF-8, empty entries, CRCs and publication")


if __name__ == "__main__":
    with TemporaryDirectory() as directory:
        check(Path(directory))
