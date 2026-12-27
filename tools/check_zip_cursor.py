"""Independent ZIP fixtures for the Slang directory and range reader."""
from io import BytesIO
import os
from pathlib import Path
from statistics import median
from struct import pack, unpack_from
from subprocess import check_call, check_output
from tempfile import TemporaryDirectory
from time import perf_counter
from warnings import catch_warnings, simplefilter
from zipfile import ZipFile, ZIP_DEFLATED

s3 = Path(os.environ.get("S3", "target/release/s3")).resolve()
with TemporaryDirectory() as folder:
    root = Path(folder)
    script = root / "test.s"
    code = root / "test.rs"
    native = root / "test"
    length = 20 * 1024 * 1024
    with ZipFile(root / "records.zip", "w") as archive:
        with archive.open("large", "w") as stream:
            for _ in range(20):
                stream.write(bytes(1024 * 1024))
            stream.write(b"END")
        archive.writestr("docs/測試", b"repeat" * 200, ZIP_DEFLATED)
        archive.writestr("empty", b"")
        archive.comment = b"example comment"

    def verify(cmd, expected, data=b""):
        output = check_output(cmd, input=data, cwd=root, timeout=20).decode()
        assert output.splitlines()[1:] == [" " + str(v) for v in expected], (cmd, output, expected)

    def compile_script():
        check_call([s3, "native", script, "--strict", "-o", code], timeout=60)
        check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", native])

    script.write_text(f"""std/zip.s.
zipnew {{kept}} {{hello}} ziptext
{{records.zip}} zipopen > zipsize >
{length} 3 zippart astext >
{length} 4 zippart >
zipnext > 0 1 zippart > zipread bytelen >
zipnext > zipread bytelen >
zipnext >
{{large}} zipseek {{>}} {{drop {{lost}} >}} if
{{absent}} zipseek > zipread >
zipcount >
""")
    expected = ["large", length + 3, "END", "outside-member", "docs/測試",
                "compressed-member", 1200, "empty", 0, "", "large",
                "missing-member", "no-current-member", 1]
    verify([s3, "run", script], expected)
    print("Slang ZIP range and compressed reads passed")
    compile_script()
    times = []
    for _ in range(15):
        start = perf_counter()
        verify([native], expected)
        times.append(1000 * (perf_counter() - start))
    print(f"20 MiB ZIP strict native median including launch {median(times):.3f} ms")

    def make(*names):
        stream = BytesIO()
        with catch_warnings(), ZipFile(stream, "w") as archive:
            simplefilter("ignore", UserWarning)
            for name in names:
                archive.writestr(name, b"content")
        return stream.getvalue()

    class Pipe(BytesIO):
        def seek(self, *args):
            raise OSError("not seekable")

    def streamed(method):
        stream = Pipe()
        with ZipFile(stream, "w", compression=method) as archive:
            archive.writestr("測試", b"content")
        return stream.getvalue()

    # Drop a descriptor marker and move the central directory four bytes
    # earlier, updating its absolute position in the end record.
    def unsigned(data):
        directory, = unpack_from("<I", data, len(data) - 6)
        marker = directory - 16
        assert data[marker:marker + 4] == b"PK\x07\x08"
        return data[:marker] + data[marker + 4:-6] + pack("<I", directory - 4) + data[-2:]

    stored = streamed(0)
    compressed = streamed(ZIP_DEFLATED)
    corrupt = bytearray(compressed)
    corrupt[corrupt.index(b"PK\x07\x08") + 4] ^= 1
    raw = make("one")
    cases = [
        (stored, "content"),
        (compressed, "content"),
        (unsigned(stored), "content"),
        (unsigned(compressed), "content"),
        (corrupt, "descriptor-mismatch"),
        (stored[:14] + b"bad!" + stored[18:], "local-sizes"),
        (make("a", "a"), "duplicate-name"),
        (make("a", "a/b"), "path-conflict"),
        (make("a/b", "a"), "path-conflict"),
        (make("../bad"), "invalid-name"),
        (raw.replace(b"one", b"not", 1), "local-name"),
        (raw.replace(b"content", b"damaged"), "bad-crc"),
        (raw[:14] + bytes(4) + raw[18:], "local-sizes"),
        (raw[:-2], "missing-directory"),
        (b"short", "missing-directory"),
        (raw, "content"),
    ]
    script.write_text("""std/zip.s.
path <_ {~path~} zipopen {drop zipread {astext} when} when >
""")
    compile_script()
    for i, (data, expected) in enumerate(cases):
        (root / str(i)).write_bytes(data)
        for command in ([s3, "run", script], [native]):
            verify(command, [expected], f"{i}\n".encode())
    print("ZIP names, local headers, CRC and truncated directories passed")
