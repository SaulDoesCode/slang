"""Compare synced foreground batches, reopen, and an explicit drain on fresh files."""
from argparse import ArgumentParser
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from zlib import crc32


def workload(staged, batches):
    init = "db flatstagecreate" if staged else "flatdbshared db flatdbcreate"
    commit = "flatstagecommit" if staged else "flatdbcommit"
    reopen = "db flatstageopen" if staged else "db flatdbopen"
    drain = "flatstagepack" if staged else "yes"
    # Sixteen unique keys per batch, repeatedly updating four groups. Every
    # value has a distinct two-byte prefix and 254 zero bytes.
    return f"""std/flatstage.s. std/sys.s.
    {{n~ {{~group~}} 4 mod 16 mul add le16
      n~ {{~group~}} 16 mul add le16 256 padbytes flatputb
      {{}} {{flaterror > 1 sysexit}} if}} row$
    {{n~ group@ 16 row &&& {commit} {{}} {{flaterror > 1 sysexit}} if}} batch$
    {{n~ le16 flatgetb {{item@ {{~all~~item~}} all@}} {{flaterror > 1 sysexit}} if}} verify$
    {init} {{}} {{flaterror > 1 sysexit}} if
    monoms start@ {batches} batch &&& monoms written@
    {reopen} {{}} {{flaterror > 1 sysexit}} if monoms opened@
    {{}} all@ 64 verify &&& {{~all~}} crc32 original@
    monoms before@ {drain} {{}} {{flaterror > 1 sysexit}} if monoms packed@
    {reopen} {{}} {{flaterror > 1 sysexit}} if
    {{}} all@ 64 verify &&&
    {{~written~}} {{~start~}} sub {{~opened~}} {{~written~}} sub
    {{~packed~}} {{~before~}} sub flatcount {{~original~}} {{~all~}} crc32 >"""


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("s3", type=Path)
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--batches", type=int, default=16)
    args = parser.parse_args()
    if args.runs < 1 or not 4 <= args.batches <= 4096:
        parser.error("use positive runs and 4..4096 batches")
    samples = [[], []]
    # Reconstruct the last batch for each key independently of both engines.
    expected = bytearray()
    for key in range(64):
        group = args.batches - 1 - (args.batches - 1 - key // 16) % 4
        expected.extend((16 * group + key % 16).to_bytes(2, "little") + bytes(254))
    reference = crc32(expected)
    for trial in range(args.runs + 1):
        for staged in (trial % 2, 1 - trial % 2):
            with TemporaryDirectory() as directory:
                src = Path(directory) / "bench.s"
                src.write_text(workload(staged, args.batches), encoding="ascii")
                output = check_output([args.s3.resolve(), "run", src], cwd=directory)
                write, reopen, pack, count, before, after = map(int, output.split())
                if count != 64 or before != after or before != reference:
                    raise ValueError(output)
                if trial:
                    samples[staged].append((write, reopen, pack, write + pack))
    print(f"{args.batches} x 16 puts, 64 keys, CRC {reference}, {args.runs} runs after warmup")
    print("median ms   foreground   reopen   drain   foreground+drain")
    for label, rows in zip(("packed", "staged"), samples):
        print(f"{label:10}", *(f"{median(column):10.1f}" for column in zip(*rows)))


if __name__ == "__main__":
    main()
