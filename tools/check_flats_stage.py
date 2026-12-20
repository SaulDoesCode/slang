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
    for background in [False, True]:
        check(cli, background)


def check(cli, background):
    rng = Random(76)
    packed = 0
    expected = {}
    with TemporaryDirectory() as directory:
        src = Path(directory) / "trace.s"
        for batch in range(1, 13):
            code = ["std/flatpack.s." if background else "std/flatstage.s.",
                    "db flatstagecreate" if batch == 1 else "db flatstageopen"]
            if background and batch % 3 == 0:
                code.append("flatpackstart")
            for _ in range(10):
                key = rng.randrange(16).to_bytes(2, "little").hex()
                if key in expected and rng.random() < 0.35:
                    code.append(f"{key} flatdelb")
                    del expected[key]
                else:
                    value = rng.randbytes(rng.choice([0, 1, 12, 45, 150, 1050])).hex()
                    code.append(f"{key} {{{value}}} flatputb")
                    expected[key] = value
            code.append("flatstagecommit")
            if batch % 3 == 0:
                code.append("flatpackwait" if background else "flatstagepack")
                packed = batch - int(background)
            code.extend(["db flatstageopen flatstageseq flatstagepacked flatcount >", "{} flatkeysb >"])
            keys = sorted(expected)
            code.extend(f"{key} flatgetb >" for key in keys)
            src.write_text("\n".join(code), encoding="ascii")
            actual = check_output([cli, "run", src], cwd=directory).decode()
            reference = f"\n {batch} {packed} {len(keys)}\n " + " ".join(keys)
            reference += "".join("\n " + expected[key] for key in keys)
            if actual != reference:
                raise ValueError(f"snapshot differed at batch {batch}: {actual[:128]!r}")
    mode = "background" if background else "synchronous"
    print(f"{mode}: 120 edits, 12 processes and 4 packs match the independent ordered model")


if __name__ == "__main__":
    main()
