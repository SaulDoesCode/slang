"""Time dense result construction in the Slang CLI, excluding startup."""
import os
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory

s3 = Path(os.environ.get("S3", "target/release/s3")).resolve()
keys = [f"{k:04x}" for k in range(32)]
patterns = [f"{p:02x}" for p in range(16)]
repeats = 10
with TemporaryDirectory() as folder:
    source = Path(folder) / "matrix.s"
    for mode, value in [("dense", "".join(patterns)), ("miss", "ff" * 16)]:
        program = ["std/flatsearch.s. std/sys.s. flatdbshared"]
        program.extend(f"{k} {value} flatputb" for k in keys)
        program.extend([" ".join(patterns) + " needles l",
                        "{ {} needles flatfindmanyb depth size@ clear } triples$",
                        "{ {} needles flatmatrixb } matrix$",
                        "triples. matrix."])
        order = []
        for i in range(9):
            for name in (["triples", "matrix"] if i % 2 else ["matrix", "triples"]):
                order.append(name)
                program.append(f"monoms start@ {repeats} {name} &&& monoms start~ sub >")
        program.append("size~ flatrows flatcolumns 31 15 flatoffset >")
        source.write_text("\n".join(program) + "\n")
        values = list(map(int, check_output([s3, "run", source]).split()))
        assert values[-4:] == ([1536, 32, 16, 15] if mode == "dense" else [0, 32, 16, -1]), values
        for name in ["triples", "matrix"]:
            times = [t / repeats for label, t in zip(order, values) if label == name]
            print(f"{mode} {name} {median(times):.3f} ms")
