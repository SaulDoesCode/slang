"""Measure time to the next durable write and through checkpoint publication."""
from argparse import ArgumentParser
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory


def script(background, poll=False):
    start = "flatpackstart" if background else "flatstagepack"
    finish = "flatpackwait" if background else "yes"
    if background and poll:
        # Only the final poll includes publication. Keep the timestamp from
        # that iteration, excluding every earlier poll from the collect column.
        finish = "{flatpackbusy 1 eq} {monoms tCollect@ flatpackpoll must} while yes"
    return f"""std/flatpack.s. std/sys.s.
    {{{{}} {{flaterror > 1 sysexit}} if}} 'must' ><
    {{n~ le16 n~ le16 512 padbytes flatputb must}} row$
    {{n~ le16 flatgetb must item@ {{~all~~item~}} all@}} checkrow$
    db flatstagecreate must 96 row &&& flatstagecommit must
    monoms t0@ {start} must monoms t1@
    0000 ff00 flatputb must flatstagecommit must monoms t2@
    {{~t2~}} tCollect@ {finish} must monoms t3@
    db flatstageopen must {{}} all@ 96 checkrow &&&
    {{~t1~}} {{~t0~}} sub {{~t2~}} {{~t0~}} sub
    {{~t3~}} {{~tCollect~}} sub {{~t3~}} {{~t0~}} sub
    flatstagepacked flatstageseq flatcount {{~all~}} crc32 >"""


def main():
    from zlib import crc32

    parser = ArgumentParser(description=__doc__)
    parser.add_argument("s3", type=Path)
    parser.add_argument("--runs", type=int, default=7)
    parser.add_argument("--poll", action="store_true",
                        help="time only the publishing poll in the collect column")
    args = parser.parse_args()
    if args.runs < 1:
        parser.error("use a positive run count")
    expected = crc32(bytes([255, 0]) + b"".join(
        n.to_bytes(2, "little") + bytes(510) for n in range(1, 96)))
    timings = [[], []]
    for trial in range(args.runs + 1):
        for background in (trial % 2, 1 - trial % 2):
            with TemporaryDirectory() as tmp:
                src = Path(tmp) / "bench.s"
                src.write_text(script(background, args.poll), encoding="ascii")
                out = check_output([args.s3.resolve(), "run", src], cwd=tmp, timeout=120)
                start, commit, collect, total, *snapshot = map(int, out.split())
                if snapshot != [1, 2, 96, expected]:
                    raise ValueError(snapshot)
                if trial:
                    timings[background].append((start, commit, collect, total))
    print(f"Median ms, {args.runs} runs after warmup, CRC {expected}")
    if args.poll:
        print("Busy polling. Collect measures only the final foreground poll.")
    print("mode               start   next commit    collect      total")
    for name, rows in zip(("synchronous", "background"), timings):
        print(f"{name:13}", *(f"{median(col):10.1f}" for col in zip(*rows)))


if __name__ == "__main__":
    main()
