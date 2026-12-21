"""Compare masked borrow probes with Aho–Corasick over adjacent XOR bytes."""
from argparse import ArgumentParser
from pathlib import Path
from random import Random
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory


def differences(data):
    # A constant XOR mask cancels between neighbors. The first byte supplies
    # the mask after a hit. One-byte patterns need a separate path.
    return bytes(a ^ b for a, b in zip(data, data[1:]))


def workload(scans=1):
    rng = Random(71)
    data = rng.randbytes(4096)
    stream = differences(data)
    patterns = []
    hits = []
    for i in range(64):
        offset = (119 + 251 * i) % (len(data) - 32)
        needle = rng.randbytes(32)
        if i % 4 == 0:
            needle = bytes(b ^ (i + 1) for b in data[offset:offset + 32])
        diff = differences(needle)
        pos = stream.find(diff)
        if pos >= 0:
            assert stream.find(diff, pos + 1) == -1
            hits.append((pos, i))
        patterns.append(needle)
    src = ["std/flatsearch.s. std/sys.s. flatdbshared",
           f"{data.hex()} arena@ 01 {stream.hex()} flatputb", "{ "]
    src += [f"{{~arena~}} {p.hex()} findxor h{i}@" for i, p in enumerate(patterns)]
    src.append("} probeall$ { {} flatsearchb")
    src += [f"flathitb pos{i}@ id{i}@ drop" for i in range(len(hits))]
    src.append("flathitb {1 sysexit} {drop drop drop} if } scanall$")
    src.append(f"monoms begin@ {scans} probeall &&& monoms probed@")
    src += [f"{differences(p).hex()} flatpatternb" for p in patterns]
    src.append("monoms inserted@ {} flatsearchb monoms built@")
    src.append(f"{scans} scanall &&& monoms done@")
    src.append("{~probed~} {~begin~} sub {~inserted~} {~probed~} sub {~built~} {~inserted~} sub {~done~} {~built~} sub >")
    src += [f"{{~h{i}~}} >" for i in range(len(patterns))]
    src += [f"{{~pos{i}~}} {{~id{i}~}} >" for i in range(len(hits))]
    expected = [stream.find(differences(p)) for p in patterns]
    expected += [n for pair in sorted(hits) for n in pair]
    return "\n".join(src), expected


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("s3", type=Path)
    parser.add_argument("--runs", type=int, default=5)
    parser.add_argument("--scans", type=int, default=1,
                        help="repeat both lookups while reusing the same trie")
    args = parser.parse_args()
    if args.runs < 1 or args.scans < 1:
        parser.error("use positive run and scan counts")
    source, expected = workload(args.scans)
    samples = []
    with TemporaryDirectory() as tmp:
        path = Path(tmp) / "probe.s"
        path.write_text(source, encoding="ascii")
        for i in range(args.runs + 1):
            out = check_output([args.s3.resolve(), "run", path], cwd=tmp, timeout=120)
            probe, insert, links, scan, *actual = map(int, out.split())
            if actual != expected:
                raise ValueError("borrow candidates differed from reference")
            if i:
                samples.append((probe, insert, links, insert + links, scan))
    print(f"Median ms, {args.runs} runs after warmup, 64 patterns, 4096 bytes, {args.scans} scans of 16 hits")
    for name, times in zip(("findxor", "insert", "failure links", "trie build", "trie scan"), zip(*samples)):
        print(name, median(times))


if __name__ == "__main__":
    main()
