"""Compare one s kernel with hand-written Rust. Run after cargo build --release."""
import argparse
import json
import os
from pathlib import Path
import statistics
import subprocess
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
OUT = ROOT / "target" / "parity"
EXT = ".exe" if os.name == "nt" else ""
S3 = ROOT / "target" / "release" / ("s3" + EXT)
SOURCE = HERE / "lanes.s"
FLAGS = ["--edition=2021", "-O", "-Cpanic=abort", "-Ctarget-cpu=native", "-Ccodegen-units=1"]


def run(*cmd):
    return subprocess.run(cmd, cwd=ROOT, stdout=subprocess.PIPE, check=True).stdout


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    generated = OUT / "native.rs"
    emit = subprocess.run([S3, "native", SOURCE, "-o", generated], cwd=ROOT,
                          stderr=subprocess.PIPE, text=True, check=True)
    if "built with the machine" in emit.stderr or "fn kb_" not in generated.read_text(encoding="utf8"):
        raise SystemExit("Expected a native SIMD kernel. " + emit.stderr)
    for source in (generated, HERE / "hand.rs"):
        run("rustc", source, *FLAGS, "--emit=link,asm,llvm-ir", "--out-dir", OUT)
    return {name: OUT / (name + EXT) for name in ("native", "hand")}


def check(bins):
    cases = [(6, 1), (17, 3), (2047, 2), (2048, 2), (2049, 5),
             (65535, 2), (65536, 2), (65537, 2)]
    for n, r in cases:
        args = [str(n), str(r), "dump"]
        expected = run(S3, "run", SOURCE, *args)
        for name, binary in bins.items():
            if run(binary, *args) != expected:
                raise SystemExit(f"{name} disagrees with the machine at {n} lanes, {r} rounds")
    print(len(cases), "complete vector comparisons passed.")


def measure(bins, count, rounds, repeats):
    args = [str(count), str(rounds), "sample"]
    expected = run(bins["hand"], *args)
    if run(bins["native"], *args) != expected:
        raise SystemExit("Warm-up samples disagree")
    times = {name: [] for name in bins}
    for i in range(repeats):
        order = list(bins)
        if i % 2:
            order.reverse()
        for name in order:
            start = time.perf_counter_ns()
            output = run(bins[name], *args)
            elapsed = (time.perf_counter_ns() - start) / 1e6
            if output != expected:
                raise SystemExit(f"{name} sample changed on repetition {i + 1}")
            times[name].append(elapsed)
    medians = {name: statistics.median(samples) for name, samples in times.items()}
    ratio = medians["native"] / medians["hand"]
    print(count, "lanes, median process ms", medians, "native / hand", round(ratio, 3))
    return dict(lanes=count, rounds=rounds, process_ms=times, median_ms=medians, ratio=ratio)


def compare(counts, rounds, repeats):
    if os.environ.get("S_FORKS") is not None:
        raise SystemExit("Unset S_FORKS to avoid timing trace output")
    bins = build()
    check(bins)
    cpus = sorted(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else None
    result = dict(flags=FLAGS, rustc=run("rustc", "-Vv").decode(), affinity=cpus,
                  runs=[measure(bins, n, rounds, repeats) for n in counts])
    (OUT / "results.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf8")
    print("Rust, LLVM IR, assembly and timings in", OUT)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lanes", type=int, nargs="+", default=[1_000_000])
    parser.add_argument("--rounds", type=int, default=12)
    parser.add_argument("--repeats", type=int, default=7)
    opts = parser.parse_args()
    if min(opts.lanes) < 6 or min(opts.rounds, opts.repeats) < 1:
        parser.error("need at least six lanes, one round and one repeat")
    compare(opts.lanes, opts.rounds, opts.repeats)
