"""Time generated programs or identical source-to-ELF builds with launch and I/O."""
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from time import perf_counter
import argparse

parser = argparse.ArgumentParser()
parser.add_argument("compilers", type=Path, nargs="+")
parser.add_argument("--reference", type=Path, action="append", default=[],
                    help="equivalent executable, repeat to compare several")
parser.add_argument("--runtime-limit", action="store_true",
                    help="read the courier stopping point from a second line")
parser.add_argument("--threshold-slot", action="store_true",
                    help="read the filter threshold from a numeric binding")
parser.add_argument("--filtered-fold", action="store_true",
                    help="subtract selected bytes from seven using a conditional fold")
parser.add_argument("--scale", choices=("inline", "frame", "chain", "identity"),
                    help="double each hit before incrementing, or use identity for a direct sum")
parser.add_argument("--seeded-passes", type=int, help="repeat a seeded reduction (default 32)")
parser.add_argument("--empty", action="store_true", help="measure the seed alone with --seeded")
workloads = parser.add_mutually_exclusive_group()
workloads.add_argument("--lists", action="store_true", help="32 passes of the list-stats example")
workloads.add_argument("--signal", action="store_true", help="runtime filter, map, sum and fold")
workloads.add_argument("--seeded", action="store_true", help="left folds with a numeric prefix")
workloads.add_argument("--filtered", type=int, choices=(0, 127, 247, 255),
                       help="map the bytes above this threshold, sum them and repeat 320 times")
workloads.add_argument("--pipeline", action="store_true", help="32 map sums and filter counts")
workloads.add_argument("--ordered", action="store_true",
                       help="map 500,000 integers to binary64 and sum from left to right")
workloads.add_argument("--columns", action="store_true",
                       help="install 50,000 signed-index updates into 8,192 cells")
workloads.add_argument("--row-loops", action="store_true",
                       help="20,000 rounds of three inherited rows with three overrides each")
workloads.add_argument("--choices", action="store_true",
                       help="32 passes of guarded operator and script selection over 32,000 items")
workloads.add_argument("--couriers", action="store_true", help="10,000,001 alternating tail calls")
workloads.add_argument("--compile", type=Path, metavar="SOURCE",
                       help="time compilation only and require identical ELF output")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
source = (root / "examples/remainder-sum.s").read_bytes()
data = b"4000000\n-2000000\n"
expected = b"\n 14000000"
if args.reference and (args.lists or args.signal or args.pipeline or args.compile):
    parser.error("--reference supports scalar, filtered and seeded reductions, --ordered, --columns, --row-loops, --choices and --couriers")
if args.runtime_limit and not args.couriers:
    parser.error("--runtime-limit requires --couriers")
if args.ordered:
    source = (root / "examples/standalone-ordered.s").read_bytes()
    assert source.count(b"argc~") == 1
    source = source.replace(b"argc~", b"amount <_ amount~")
    data = b"500000\n"
    expected = b"\n 41666633333.12876"
if args.columns:
    source = (root / "examples/standalone-columns.s").read_bytes()
    # A full permutation each round. Every fourth destination is
    # relative to the end of the row. Preserve leading zeros.
    width = 8192
    indices = [(i * 37) % width - (width if i % 4 == 0 else 0) for i in range(50000)]
    values = [f"{i % 10000:04d}" for i in range(len(indices))]
    row = ["-"] * width
    data = ("\n".join((" ".join(map(str, indices)), " ".join(values), " ".join(row))) + "\n").encode()
    for index, value in zip(indices, values):
        row[index] = value
    expected = ("\n " + " ".join(row)).encode()
if args.row_loops:
    source = (root / "examples/standalone-row-loops.s").read_bytes()
    loop = b"count~ inherit &&&"
    assert source.count(loop) == 1
    source = source.replace(loop, b"{ " + loop + b" } update$ 20000 update.")
    data = b"a b c\nx y z\n"
    # Descending edge order gives column zero its final value.
    # Column two survives inheritance through all three states.
    expected = b"\n 0700 0880 0200"
if args.choices:
    source = (root / "examples/standalone-divergent.s").read_bytes()
    setup, mapping = source.replace(b"argc~ fill", b"size <_ size~ fill").split("⟪".encode())
    source = setup + "{ ⟪".encode() + mapping + b"} calculate$ 32 calculate.\n"
    data = b"32000\n"
    # The first five values are 8, 9, 0, 1 and 9. From 5 onward
    # each item contributes twice its index plus 3.
    total = 8 + 9 + 0 + 1 + 9 + sum(2 * x + 3 for x in range(5, 32000))
    expected = f"\n {total}".encode() * 32
if args.couriers:
    source = (root / "examples/tail-calls.s").read_bytes()
    data = b"10000001\n"
    if args.runtime_limit:
        source = source.replace(b"remaining~ 0", b"remaining~ limit~")
        source = source.replace(b"0 west#", b"limit <_ 0 west#")
        data = b"10000005\n4\n"
    expected = b"\n 5000001 5000000"
if args.empty and not args.seeded:
    parser.error("--empty requires --seeded")
if args.seeded_passes is not None and (not args.seeded or args.seeded_passes < 1):
    parser.error("--seeded-passes needs --seeded and a positive repeat count")
if args.seeded:
    passes = args.seeded_passes or 32
    source = (b"std/line.s. {7 row spill {sub} fold >} measure$ row byte_stdin "
              + f"{passes} measure.".encode())
    data = b"" if args.empty else bytes(range(256)) * 128
    expected = f"\n {7 - sum(data)}".encode() * passes
if args.filtered_fold and (args.filtered is None or args.scale):
    parser.error("--filtered-fold requires --filtered and excludes --scale")
if (args.threshold_slot or args.scale) and args.filtered is None:
    parser.error("--threshold-slot and --scale require --filtered")
if args.filtered is not None:
    setup = f"{args.filtered} cutoff# " if args.threshold_slot else ""
    threshold = "cutoff~" if args.threshold_slot else str(args.filtered)
    callback = "inc"
    if args.scale == "inline":
        callback = "2 mul inc"
    if args.scale == "frame":
        setup = "{1 frame :x@ :x~ 2 mul endframe} 'scale' >< " + setup
        callback = "scale inc"
    if args.scale == "chain":
        setup = "{1 frame :x@ :x~ 2 mul inc endframe} 'scale' >< " + setup
        callback = "scale"
    direct = args.scale == "identity"
    transform = "" if direct else f"{{{callback}}} map "
    source = (f"std/line.s. {setup}{{row spill {{{threshold} gt}} filter {transform}sum >}} "
              "measure$ row byte_stdin 320 measure.").encode()
    data = bytes(range(256)) * 128
    factor = 2 if args.scale and not direct else 1
    offset = 0 if direct else 1
    expected = f"\n {sum(factor * x + offset for x in data if x > args.filtered)}".encode() * 320
    if args.filtered_fold:
        source = (f"std/line.s. {setup}{{7 row spill {{dup {threshold} gt {{sub}} {{drop}} if}} fold >}} "
                  "measure$ row byte_stdin 320 measure.").encode()
        expected = f"\n {7 - sum(x for x in data if x > args.filtered)}".encode() * 320
if args.pipeline:
    source = (b"std/line.s. {row spill {inc} map sum > row spill {127 gt} filter count >} "
              b"measure$ row byte_stdin 32 measure.")
    data = bytes(range(256)) * 128
    expected = f"\n {sum(data) + len(data)}\n {len(data) // 2}".encode() * 32
if args.signal:
    source = (root / "examples/signal-window.s").read_bytes()
    groups = 6553
    data = b"2\n" + b"-4 0 2 -7 3 " * groups + b"\n"
    # Each group contributes 74 energy and sums to -6.
    # Left subtraction is twice the first item minus the sum.
    expected = f"\n {74 * groups}\n {6 * groups - 8}".encode()
if args.lists:
    # Repeat only the three output lines. The input is parsed once.
    source = (root / "examples/list-stats.s").read_bytes()
    setup, body = source.split(b"samples /l\n")
    source = setup + b"samples /l\n{ " + body + b" } stats$ 32 stats."
    data = b"1 -1 " * 16384 + b"\n"
    expected = b"\n -1 1\n 0\n 1" * 32
with TemporaryDirectory() as tmp:
    programs = {}
    context = {"env": {"PATH": ""}, "cwd": root / "core"}
    if args.compile:
        data = args.compile.read_bytes()
        programs = {compiler.resolve(): compiler for compiler in args.compilers}
        expected = check_output([next(iter(programs))], input=data, timeout=10, **context)
        assert expected.startswith(b"\x7fELF")
    else:
        for index, compiler in enumerate(args.compilers):
            app = Path(tmp) / f"sum{index}"
            app.write_bytes(check_output([compiler.resolve()], input=source, timeout=10, **context))
            app.chmod(0o700)
            programs[app] = compiler
    for reference in args.reference:
        programs[reference.resolve()] = reference
    order = list(programs)
    runs = {app: [] for app in order}
    for iteration in range(14):
        for app in order:
            start = perf_counter()
            output = check_output([app], input=data, timeout=10, **(context if args.compile else {}))
            elapsed = (perf_counter() - start) * 1000
            assert output == expected, (app, output[:60])
            if iteration >= 3:
                runs[app].append(elapsed)
        order.append(order.pop(0))
    for app, samples in runs.items():
        print(f"{programs[app]} median {median(samples):.3f} ms "
              f"(range {min(samples):.3f} to {max(samples):.3f})")
