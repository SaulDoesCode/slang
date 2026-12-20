"""Time repeated one-batch advances over an already loaded ordered workspace."""
from argparse import ArgumentParser
from pathlib import Path
from statistics import median
from struct import pack
from subprocess import check_output
from tempfile import TemporaryDirectory
from zlib import crc32

from bench_flats_replay import frame


def image():
    # All edits replace existing keys. The untouched key column can stay shared.
    rows = [bytes([key]) * 32 for key in range(256)]

    def put(key):
        return pack("<BHHB", 0, 1, 32, key) + rows[key]

    initial = b"".join(put(k) for k in range(256))
    parts = [b"FLATSTG1", frame(pack("<I", 0)), frame(pack("<II", 1, 256) + initial)]
    for seq in range(2, 66):
        key = seq * 37 % 256
        rows[key] = pack("<I", seq) * 8
        parts.append(frame(pack("<II", seq, 1) + put(key)))
    return b"".join(parts), crc32(b"".join(rows))


SOURCE = """std/flatstage.s. std/sys.s.
{{} {flaterror > 1 sysexit} if} 'must' ><
db 1 flatstageopenstep must
{1 flatstageadvance must} advanceone$
monoms start@ 64 advanceone &&& monoms stop@
{n~ le8 flatgetb must item@ {~all~~item~} all@} checkrow$
{} all@ 256 checkrow &&&
{~stop~} {~start~} sub flatstageseq flatstageremaining flatcount {~all~} crc32 >
"""


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("binaries", type=Path, nargs="+")
    parser.add_argument("--runs", type=int, default=5)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("use a positive run count")
    blob, crc = image()
    times = {cli: [] for cli in args.binaries}
    with TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "db").write_bytes(blob)
        (root / "bench.s").write_text(SOURCE, encoding="ascii")
        for trial in range(args.runs + 1):
            for cli in args.binaries[::1 if trial % 2 else -1]:
                out = check_output([cli.resolve(), "run", "bench.s"], cwd=tmp, timeout=120)
                elapsed, *state = map(int, out.split())
                if state != [65, 0, 256, crc] or (root / "db").read_bytes() != blob:
                    raise ValueError(state)
                if trial:
                    times[cli].append(elapsed)
    print(f"Median ms, {args.runs} runs after warmup, 64 advances, 256 keys, CRC {crc}")
    for cli, samples in times.items():
        print(cli, median(samples))


if __name__ == "__main__":
    main()
