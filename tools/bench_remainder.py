"""Compare complete processes on the same signed eight-entry reduction."""
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from time import perf_counter
import argparse

parser = argparse.ArgumentParser()
parser.add_argument("compilers", type=Path, nargs="+")
parser.add_argument("--reference", type=Path, help="equivalent executable reading count and start")
args = parser.parse_args()
source = (Path(__file__).resolve().parents[1] / "examples/remainder-sum.s").read_bytes()
with TemporaryDirectory() as tmp:
    programs = {}
    for index, compiler in enumerate(args.compilers):
        app = Path(tmp) / f"sum{index}"
        app.write_bytes(check_output([compiler.resolve()], input=source, env={"PATH": ""}))
        app.chmod(0o700)
        programs[app] = compiler
    if args.reference:
        programs[args.reference.resolve()] = args.reference
    order = list(programs)
    runs = {app: [] for app in order}
    for iteration in range(14):
        for app in order:
            start = perf_counter()
            output = check_output([app], input=b"4000000\n-2000000\n", timeout=10)
            elapsed = (perf_counter() - start) * 1000
            assert output == b"\n 14000000", (app, output[:60])
            if iteration >= 3:
                runs[app].append(elapsed)
        order.append(order.pop(0))
    for app, samples in runs.items():
        print(f"{programs[app]} median {median(samples):.3f} ms "
              f"(range {min(samples):.3f} to {max(samples):.3f})")
