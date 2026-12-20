"""Compare raw and packed recovery across fresh CLI processes with an ordered map."""
from argparse import ArgumentParser
from pathlib import Path
from random import Random
from subprocess import check_output
from tempfile import TemporaryDirectory


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("s3", type=Path)
    cli = parser.parse_args().s3.resolve()
    for mode in ("synchronous", "background", "scheduled"):
        check(cli, mode)


def check(cli, mode):
    background = mode == "background"
    backlog = 0
    rng = Random(76)
    packed = 0
    expected = {}
    with TemporaryDirectory() as directory:
        src = Path(directory) / "trace.s"
        for batch in range(1, 13):
            code = ["std/flatpack.s." if mode != "synchronous" else "std/flatstage.s.",
                    "db flatstagecreate" if batch == 1 else "db flatstageopen"]
            if background and batch % 3 == 0:
                code.append("flatpackstart")
            batch_bytes = 20  # frame, sequence and operation count
            for _ in range(10):
                batch_bytes += 7  # tag, lengths and two-byte key
                key = rng.randrange(16).to_bytes(2, "little").hex()
                if key in expected and rng.random() < 0.35:
                    code.append(f"{key} flatdelb")
                    del expected[key]
                else:
                    value = rng.randbytes(rng.choice([0, 1, 12, 45, 150, 1050])).hex()
                    code.append(f"{key} {{{value}}} flatputb")
                    expected[key] = value
                    batch_bytes += len(value) // 2
            code.append("flatstagecommit")
            backlog += batch_bytes
            if mode == "scheduled":
                code.append("900000 3 16777216 flatpackstep flatpackwait")
            if batch % 3 == 0:
                if mode != "scheduled":
                    code.append("flatpackwait" if background else "flatstagepack")
                backlog = batch_bytes if background else 0
                packed = batch - int(background)
            code.extend(["flatstagebacklog db flatstageopen flatstagebacklog flatstageseq flatstagepacked flatcount >", "{} flatkeysb >"])
            keys = sorted(expected)
            code.extend(f"{key} flatgetb >" for key in keys)
            src.write_text("\n".join(code), encoding="ascii")
            actual = check_output([cli, "run", src], cwd=directory).decode()
            reference = f"\n {backlog} {backlog} {batch} {packed} {len(keys)}\n " + " ".join(keys)
            reference += "".join("\n " + expected[key] for key in keys)
            if actual != reference:
                raise ValueError(f"snapshot differed at batch {batch}: {actual[:128]!r}")
    print(f"{mode}: 120 edits, 12 processes and 4 packs match the independent ordered model")


if __name__ == "__main__":
    main()
