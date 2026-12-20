"""Compare replaying the full staged log with refreshing a clean reader."""
from argparse import ArgumentParser
from pathlib import Path
from statistics import median
from struct import pack
from subprocess import check_output
from tempfile import TemporaryDirectory
from zlib import crc32


def frame(payload):
    length = pack("<I", len(payload))
    return length + pack("<II", crc32(length), crc32(payload)) + payload


def batch(seq):
    key = (seq - 1) % 32
    value = pack("<I", seq) * 64
    entry = pack("<BHHB", 0, 1, len(value), key) + value
    return frame(pack("<II", seq, 1) + entry)


def measure(cli, base, tail, refresh):
    action = "8 flatstagerefresh" if refresh else "db flatstageopen"
    source = f"""std/flatstage.s. std/sys.s.
    {{{{}} {{flaterror > 1 sysexit}} if}} 'must' ><
    db flatstageopen must db 0 0 readbytes must old@
    delta 0 0 readbytes must extra@
    db {{~old~}} {{~extra~}} appendbytes must drop
    monoms start@ {action} must monoms stop@
    {{n~ le8 flatgetb must item@ {{~all~~item~}} all@}} checkrow$
    {{}} all@ 32 checkrow &&&
    {{~stop~}} {{~start~}} sub flatstageseq flatstageremaining flatcount {{~all~}} crc32 >"""
    with TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "db").write_bytes(base)
        (root / "delta").write_bytes(tail)
        (root / "bench.s").write_text(source, encoding="ascii")
        out = check_output([cli, "run", "bench.s"], cwd=tmp, timeout=120)
        elapsed, *state = map(int, out.split())
        return elapsed, state


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("s3", type=Path)
    parser.add_argument("--runs", type=int, default=7)
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("use a positive run count")
    base = b"FLATSTG1" + frame(pack("<I", 0)) + b"".join(batch(i) for i in range(1, 129))
    tail = b"".join(batch(i) for i in range(129, 137))
    values = b"".join(pack("<I", i) * 64 for i in [*range(129, 137), *range(105, 129)])
    expected = [136, 0, 32, crc32(values)]
    timings = [[], []]
    for trial in range(args.runs + 1):
        for refresh in (trial % 2, 1 - trial % 2):
            elapsed, state = measure(args.s3.resolve(), base, tail, refresh)
            if state != expected:
                raise ValueError(state)
            if trial:
                timings[refresh].append(elapsed)
    print(f"Median ms, {args.runs} runs after warmup, CRC {expected[-1]}")
    print(f"reopen 136 batches {median(timings[0])}, refresh last 8 {median(timings[1])}")


if __name__ == "__main__":
    main()
