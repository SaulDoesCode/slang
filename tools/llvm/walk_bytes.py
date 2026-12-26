"""Check or regenerate the reader and cell writer embedded in the Slang linker."""
from pathlib import Path
import re
from subprocess import run
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
ELF = ROOT / "core/src/bend/elf.s"


def assemble(name, weighted, columns=False):
    with TemporaryDirectory() as tmp:
        obj, raw = Path(tmp) / "code.o", Path(tmp) / "code.bin"
        flags = ["--defsym", "WEIGHTED=1"] if weighted else []
        if columns:
            flags.extend(["--defsym", "COLUMNS=1"])
        run(["as", "--64", *flags, ROOT / f"tools/llvm/{name}.S", "-o", obj], check=True)
        run(["objcopy", "-O", "binary", "-j", ".text", obj, raw], check=True)
        return raw.read_bytes()


if __name__ == "__main__":
    source = ELF.read_text()
    for key, name in (("reader", "fields"), ("writer", "unit_cells")):
        for weighted in (False, True):
            suffix = "} " + key + ("@?" if weighted else "@ ")
            pattern = r"\{[0-9a-f]+\} " + key + (r"@\?" if weighted else r"@(?!\?)")
            replacement = "{" + assemble(name, weighted).hex() + suffix.rstrip()
            source, count = re.subn(pattern, replacement, source)
            assert count == 1, (name, weighted, count)
    source, count = re.subn(r"\{[0-9a-f]+\} columnreader@", "{" + assemble("fields", True, True).hex() + "} columnreader@", source)
    assert count == 1
    if sys.argv[1:] == ["--write"]:
        ELF.write_text(source)
    elif source != ELF.read_text():
        sys.exit("Stale native bytes. Run tools/llvm/walk_bytes.py --write")
