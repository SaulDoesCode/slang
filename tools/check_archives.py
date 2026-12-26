"""Exercise the public Slang archive words with independent format readers."""
import gzip
import io
import os
from pathlib import Path
from subprocess import check_output
import tarfile
from tempfile import TemporaryDirectory
from xml.etree import ElementTree as ET
from zipfile import ZIP_DEFLATED, ZIP_STORED, ZipFile
import zlib

ROOT = Path(__file__).resolve().parents[1]
S3 = Path(os.environ.get("S3", ROOT / "target/release/s3")).resolve()


def check(root):
    raw = bytes(range(256)) * 257
    (root / "raw.bin").write_bytes(raw)
    # 1 x 1 PNG fixture
    png = bytes.fromhex("89504e470d0a1a0a0000000d4948445200000001000000010804000000b51c0c02"
                        "0000000b4944415478da6364f80f00010501012718e3660000000049454e44ae426082")
    (root / "cover.png").write_bytes(png)
    src = root / "formats.s"
    src.write_text("""std/all.s.
{raw.bin} {raw.gz} gzipfile drop
{raw.bin} 0 0 readbytes deflatebytes >
zipnew zipcompress {binary} {raw.bin} zipfile
tarnew {nested/測試.bin} {raw.bin} tarfile
{empty} {} taradd {notes.txt} {one & two} tartext
{bundle.tar} tarsave {bundle.tgz} tgzsave
{urn:example:book} {en} {Salt & Light} {O'Reilly} epubnew
{body ~_lb~ margin: 1em ~_rb~} epubstyle
{cover.png} 0 0 readbytes epubcover
{<One>} {Two & three
Another line.} epubchapter
{二} {End.} epubchapter
{book.epub} epubsave
{extra} {still here} ziptext
{original.zip} zipsave
{second.epub} epubsave
""")
    compressed = bytes.fromhex(check_output([S3, "run", src], cwd=root).decode())
    assert zlib.decompress(compressed, -15) == raw
    member = (root / "raw.gz").read_bytes()
    assert gzip.decompress(member) == raw and len(member) < len(raw)
    plain = (root / "bundle.tar").read_bytes()
    assert gzip.decompress((root / "bundle.tgz").read_bytes()) == plain
    assert plain.endswith(bytes(1024)) and len(plain) % 512 == 0
    with tarfile.open(root / "bundle.tgz") as archive:
        assert archive.getnames() == ["nested/測試.bin", "empty", "notes.txt"]
        for entry, data in zip(archive, [raw, b"", b"one & two"]):
            assert entry.isfile() and entry.mode == 0o644 and entry.mtime == 0
            assert archive.extractfile(entry).read() == data
    with ZipFile(root / "original.zip") as archive:
        assert archive.getinfo("binary").compress_type == ZIP_DEFLATED
        assert archive.read("binary") == raw and archive.read("extra") == b"still here"
    book = (root / "book.epub").read_bytes()
    assert book == (root / "second.epub").read_bytes()
    with ZipFile(io.BytesIO(book)) as archive:
        assert archive.testzip() is None
        first = archive.infolist()[0]
        assert first.filename == "mimetype" and first.compress_type == ZIP_STORED
        assert book[28:30] == b"\0\0" and book[38:58] == b"application/epub+zip"
        xml = lambda name: ET.fromstring(archive.read(name))
        opf = xml("META-INF/container.xml").find(".//{*}rootfile").get("full-path")
        package = xml(opf)
        assert package.find(".//{*}title").text == "Salt & Light"
        assert package.find(".//{*}creator").text == "O'Reilly"
        items = {item.get("id"): item.get("href") for item in package.findall(".//{*}item")}
        for href in items.values():
            assert "EPUB/" + href in archive.namelist()
        spine = [items[i.get("idref")] for i in package.findall(".//{*}itemref")]
        links = xml("EPUB/nav.xhtml").findall(".//{*}a")
        assert [a.get("href") for a in links] == spine == ["ch1.xhtml", "ch2.xhtml"]
        assert [a.text for a in links] == ["<One>", "二"]
        paragraphs = xml("EPUB/ch1.xhtml").findall(".//{*}p")
        assert [p.text for p in paragraphs] == ["Two & three", "Another line."]
        assert xml("EPUB/ch2.xhtml").find(".//{*}p").text == "End."
        assert archive.read("EPUB/cover.png") == png
        assert b"margin: 1em" in archive.read("EPUB/style.css")
    print(f"{len(raw)} bytes -> {len(member)} gzip, {len(plain)} tar -> {(root / 'bundle.tgz').stat().st_size} tgz")
    print(f"Verified ZIP builder isolation and {len(book)}-byte EPUB, cover, stylesheet, navigation and spine")


if __name__ == "__main__":
    with TemporaryDirectory() as directory:
        check(Path(directory))
