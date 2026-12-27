"""Check range reads against independent ustar headers and a sparse payload."""
import os
from pathlib import Path
from statistics import median
from subprocess import check_call, check_output
import tarfile
from tempfile import TemporaryDirectory
from time import perf_counter

s3 = Path(os.environ.get("S3", "target/release/s3")).resolve()


def header(name, size=0, kind=tarfile.REGTYPE):
    entry = tarfile.TarInfo(name)
    entry.type = kind
    entry.size = size
    return entry.tobuf(tarfile.USTAR_FORMAT)


def broken_size():
    block = bytearray(header("bad"))
    block[124] = ord("8")
    block[148:156] = b" " * 8
    block[148:156] = b"%06o\0 " % sum(block)
    return block


with TemporaryDirectory() as folder:
    root = Path(folder)
    length = 80 * 1024 * 1024 + 3
    name = "books/" + "a" * 95
    with (root / "large.tar").open("wb") as archive:
        archive.write(header(name, length))
        archive.seek(length - 3, 1)
        archive.write(b"END" + bytes(509))
        archive.write(header("empty"))
        archive.write(header("notes/測試", 2))
        archive.write(b"ok" + bytes(510 + 1024))

    source = root / "scan.s"
    source.write_text(f"""std/tar.s.
{{large.tar}} taropen > tarsize >
{length - 3} 3 tarpart astext >
{length} 1 tarpart {{drop {{unexpected}}}} {{}} if >
-1 1 tarpart >
tarnext > tarsize > 0 0 tarpart bytelen >
tarnext > 0 2 tarpart astext >
tarnext {{}} same {{done}} {{bad-end}} if >
0 1 tarpart >
""")
    expected = [name, str(length), "END", "outside-member", "invalid-range",
                "empty", "0", "0", "notes/測試", "ok", "done", "no-current-member"]

    def verify(command, lines):
        output = check_output(command, cwd=root).decode().strip().splitlines()
        assert [x.strip() for x in output] == lines, (command, output, lines)

    def compare(lines):
        code, binary = root / "scan.rs", root / "scan"
        check_call([s3, "native", source, "--strict", "-o", code])
        check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", binary])
        verify([s3, "run", source], lines)
        verify([binary], lines)
        return binary

    binary = compare(expected)
    times = []
    for _ in range(15):
        start = perf_counter()
        verify([binary], expected)
        times.append((perf_counter() - start) * 1000)
    print(f"80 MiB sparse tar, strict native median including launch {median(times):.3f} ms")

    cases = [
        (b"X" + header("name")[1:], "bad-checksum"),
        (broken_size(), "invalid-octal"),
        (header("../escape"), "invalid-name"),
        (header("link", kind=tarfile.SYMTYPE), "unsupported-type"),
        (bytes(512) + header("late"), "missing-end-block"),
        (bytes(511), "invalid read length"),
    ]
    program = ["std/tar.s."]
    for i, (data, _) in enumerate(cases):
        (root / str(i)).write_bytes(data)
        program.append(f"{{{i}}} taropen {{drop {{unexpected}}}} {{}} if >")
    source.write_text("\n".join(program) + "\n")
    compare([message for _, message in cases])
    print("Malformed tar and unsafe path checks passed")

    # Exercise both exact field boundaries with a multibyte prefix.
    full = "測" * 51 + "ab/" + "x" * 100
    nested = "a/" + "b" * 120 + "/c"
    source.write_text(f"""std/tar.s.
tarnew {{{full}}} {{one}} tartext
{{{nested}}} {{two}} tartext
{{saved.tar}} tarsave
{{saved.tar}} taropen > tarnext >
tarnew {{{'x' * 101}}} {{data}} tartext tarerror >
tarnew {{{'x' * 156}/y}} {{data}} tartext tarerror >
""")
    verify([s3, "run", source], [full, nested, "name-too-long", "name-too-long"])
    with tarfile.open(root / "saved.tar") as saved:
        assert saved.getnames() == [full, nested]
        assert saved.extractfile(full).read() == b"one"
        assert saved.extractfile(nested).read() == b"two"
    print("Slang ustar prefix and leaf boundaries passed")
