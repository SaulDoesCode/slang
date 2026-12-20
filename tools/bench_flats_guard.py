"""Compare full-file guards on two CLI builds, alternating order per trial."""
from argparse import ArgumentParser
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory

SOURCE = """std/bytes.s. std/sys.s.
{{} {> 1 sysexit} if} 'must' ><
db 0 0 readbytes must base@
{db {~base~} ab appendbytes must drop {~base~ab} base@} appendone$
{db {~base~} {~base~} publishbytes must drop} replaceone$
monoms begin@ 8 appendone &&& monoms middle@ 8 replaceone &&& monoms end@
{~middle~} {~begin~} sub {~end~} {~middle~} sub >
"""


def trial(binary, data):
    with TemporaryDirectory() as folder:
        db = Path(folder) / "db"
        src = Path(folder) / "guard.s"
        db.write_bytes(data)
        src.write_text(SOURCE, encoding="ascii")
        out = check_output([binary.resolve(), "run", src], cwd=folder, timeout=120)
        if db.read_bytes() != data + b"\xab" * 8:
            raise ValueError("file contents changed unexpectedly")
        append, replace = map(int, out.split())
        return append, replace


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("binaries", type=Path, nargs="+")
    parser.add_argument("--runs", type=int, default=7)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("use a positive run count")
    data = bytes(range(256)) * 4096
    samples = {binary: [] for binary in args.binaries}
    for i in range(args.runs + 1):
        for binary in args.binaries[::1 if i % 2 else -1]:
            row = trial(binary, data)
            if i:
                samples[binary].append(row)
    print(f"1 MiB file, median ms per 8 synced operations, {args.runs} runs after warmup")
    for binary, rows in samples.items():
        append, replace = map(median, zip(*rows))
        print(f"{binary}  append {append}  replace {replace}")
