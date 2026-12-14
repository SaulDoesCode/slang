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


def build(llvm, reference):
    OUT.mkdir(parents=True, exist_ok=True)
    generated = OUT / "native.rs"
    emit = subprocess.run([S3, "native", SOURCE, "-o", generated], cwd=ROOT,
                          stderr=subprocess.PIPE, text=True, check=True)
    if "built with the machine" in emit.stderr or "fn kb_" not in generated.read_text(encoding="utf8"):
        raise SystemExit("Expected a native SIMD kernel. " + emit.stderr)
    for source in (generated, HERE / "hand.rs"):
        run("rustc", source, *FLAGS, "--emit=link,asm,llvm-ir", "--out-dir", OUT)
    bins = {name: OUT / (name + EXT) for name in ("native", "hand")}
    if reference:
        old = OUT / "previous.rs"
        run(reference, "native", SOURCE, "-o", old)
        if "fn kb_" not in old.read_text(encoding="utf8"):
            raise SystemExit("Reference binary did not emit a numeric kernel")
        bins["previous"] = OUT / ("previous" + EXT)
        run("rustc", old, *FLAGS, "--emit=link,asm,llvm-ir", "--out-dir", OUT)
    if llvm:
        bins["llvm"] = OUT / ("hybrid" + EXT)
        run(S3, "llvm", SOURCE, "-o", bins["llvm"], "--keep")
        trace = subprocess.run([bins["llvm"], "17", "3", "sample"], cwd=ROOT, check=True,
                               env={**os.environ, "S_FORKS": "1"}, capture_output=True)
        if trace.stderr.count(b"LLVM kernel") != 3 or trace.stderr.count(b"in-place") != 3:
            raise SystemExit(f"Expected three in-place LLVM passes, got {trace.stderr!r}")
    return bins


def ownership_checks(native):
    alias = OUT / ("alias" + EXT)
    source = HERE / "alias.s"
    run(S3, "native", source, "-o", alias)
    env = {**os.environ, "S_FORKS": "1"}
    for n in (17, 65536, 2**21 + 3):
        # Exercise a partial final chunk and two workers on multicore hosts.
        mode = "dump" if n <= 65536 else "sample"
        args = (str(n), "3", mode)
        for binary, marker, rounds in [(native, b"in-place", 3), (alias, b"separate", 1)]:
            trace = subprocess.run([binary, *args], cwd=ROOT, capture_output=True, env=env, check=True)
            if trace.stderr.count(marker) != 1 or f"{rounds} round(s)".encode() not in trace.stderr:
                raise SystemExit(f"Unexpected ownership at {n}: {trace.stderr!r}")
            if n <= 65536 and trace.stderr.count(b"1 worker(s)") != 1:
                raise SystemExit(f"Unexpected scheduling at {n}: {trace.stderr!r}")
            if binary == native:
                expected = run(OUT / ("hand" + EXT), *args)
            elif mode == "dump":
                expected = run(S3, "run", source, *args)
            else:
                expected = f"\n 0.25 {3*(n-1)+0.25} {n-1}".encode()
            if trace.stdout != expected:
                raise SystemExit(f"{binary} produced incorrect values at {n}")
    print("Shared and unique native columns passed at three sizes.")


def round_checks(bins):
    native, hand = bins["native"], bins["hand"]
    env = {**os.environ, "S_FORKS": "1"}
    for count in ("0", "1", "9"):
        args = ("17", count, "dump")
        expected = run(S3, "run", SOURCE, *args)
        if run(native, *args) != expected:
            raise SystemExit(f"Round count mismatch at {count}")
    for bad in ("-1", "3.25", "oops", "NaN", "inf"):
        for args in [("17", bad, "sample"), (bad, "3", "sample")]:
            for name in ("native", "llvm"):
                if name not in bins:
                    continue
                result = subprocess.run([bins[name], *args], cwd=ROOT, capture_output=True, timeout=5)
                expected = f"repeat count must be a whole number >= 0, got '{bad}'".encode()
                if result.returncode != 1 or expected not in result.stderr or result.stdout:
                    raise SystemExit(f"Invalid repeat count accepted or misreported: {name} {args} {result}")
    # Check every result across an uneven split, including the scalar tail.
    args = (str(2**19 + 3), "9", "dump")
    trace = subprocess.run([native, *args], cwd=ROOT, capture_output=True, env=env, check=True)
    if trace.stdout != run(hand, *args) or trace.stderr.count(b"9 round(s)") != 1:
        raise SystemExit(f"Wrong batched output or trace: {trace.stderr!r}")
    # Keep gain and bias as runtime values. The same executable must handle
    # different signs and magnitudes without freezing either at compile time.
    captured = OUT / ("invariant" + EXT)
    src = HERE / "invariant.s"
    run(S3, "native", src, "-o", captured)
    for args in [("17", "9", "0.5", "-2"), ("31", "9", "-2", "1")]:
        trace = subprocess.run([captured, *args], cwd=ROOT, capture_output=True, env=env, check=True)
        if trace.stdout != run(S3, "run", src, *args) or trace.stderr.count(b"9 round(s)") != 1:
            raise SystemExit(f"Invariant capture failed at {args}: {trace.stderr!r}")
    args = (str(2**19 + 3), "9", "2", "1")
    trace = subprocess.run([captured, *args], cwd=ROOT, capture_output=True, env=env, check=True)
    # Repeated x -> 2x + 1 has the exact result 512(x+1)-1 after nine rounds.
    values = trace.stdout.split()
    if (trace.stderr.count(b"9 round(s)") != 1 or len(values) != int(args[0])
            or any(int(value) != 512 * (i + 1) - 1 for i, value in enumerate(values))):
        raise SystemExit("Captured scalars changed across the split")
    for name in ("counter", "dependent", "observed"):
        source = HERE / (name + ".s")
        binary = OUT / (name + EXT)
        run(S3, "native", source, "-o", binary)
        args = ("23", "9")
        trace = subprocess.run([binary, *args], cwd=ROOT, capture_output=True, env=env, check=True)
        if trace.stdout != run(S3, "run", source, *args) or b"9 round(s)" in trace.stderr:
            raise SystemExit(f"Loop carried a dependency or effect: {name}")
    print("Loop counts, uneven batches, invariant and changing captures, and visible rounds passed.")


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
    if any(run(binary, *args) != expected for binary in bins.values()):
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


def compare(counts, rounds, repeats, llvm, reference):
    if os.environ.get("S_FORKS") is not None:
        raise SystemExit("Unset S_FORKS to avoid timing trace output")
    bins = build(llvm, reference)
    ownership_checks(bins["native"])
    round_checks(bins)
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
    parser.add_argument("--llvm", action="store_true", help="also compile and time s3 llvm")
    parser.add_argument("--reference", type=Path, help="also benchmark native Rust emitted by a previous s3")
    opts = parser.parse_args()
    if min(opts.lanes) < 6 or min(opts.rounds, opts.repeats) < 1:
        parser.error("need at least six lanes, one round and one repeat")
    compare(opts.lanes, opts.rounds, opts.repeats, opts.llvm, opts.reference)
