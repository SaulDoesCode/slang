"""Check Slang ELF layout and relocations through the CLI and freestanding linker."""
import os
from pathlib import Path
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
cli = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
bend = root / "core/src/bend"
linker = "".join((bend / f"loop-{part}.s").read_text() for part in ("link", "runtime"))


with TemporaryDirectory() as temp:
    folder = Path(temp)
    program = folder / "link.s"
    binary = folder / "link"
    empty = folder / "empty"
    program.write_text("")
    check_call([cli, "standalone", "--loops", program, "-o", empty])
    reference = empty.read_bytes()
    assert check_output([empty]) == b""

    def build(body):
        program.write_text(linker + "\nheader. prelude. " + body + " runtime. link.\n")
        check_call([cli, "standalone", "--loops", program, "-o", binary])
        return [[cli, "run", program], [binary]]

    for command in build(""):
        data = check_output(command, timeout=10)
        assert bytes(map(int, data.split())) == reference

    values = [-2147483648, -65537, -256, -1, 0, 255, 65536, 16777216, 2147483647]
    body = "reserve. label~ target# jump. "
    body += " ".join(f"{value} value# dword." for value in values)
    body += " mark."
    insert = bytes([233]) + (4 * len(values)).to_bytes(4, "little")
    insert += b"".join(v.to_bytes(4, "little", signed=True) for v in values)
    for command in build(body):
        data = bytes(map(int, check_output(command, timeout=10).split()))
        assert len(data) == len(reference) + len(insert) and insert in data
        for offset in (96, 104):
            assert int.from_bytes(data[offset:offset + 8], "little") == len(data)
        image = folder / "test"
        image.write_bytes(data)
        image.chmod(0o700)
        assert check_output([image], timeout=2) == b""
    for command in build("reserve. label~ target# jump."):
        error = run(command, capture_output=True, timeout=10)
        assert error.returncode == 2 and error.stdout.strip() == b"invalid loop program", error
    print("Slang linker matches the seed ELF, runs relocated code and rejects unresolved labels")
