"""Check changing script choices and optionally time interleaved whole processes."""
import argparse
from collections import Counter
import json
import math
import os
from pathlib import Path
import random
import statistics
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
S3 = ROOT / "target/release/s3"
sys.path.insert(0, str(HERE.parent))
from check_echo import inputs


def traces():
    rng = random.Random(2026)
    yield "fixed", [0] * 200
    yield "alternating", [0, 1] * 100
    uniform = [0, 1, 2, 3] * 50
    rng.shuffle(uniform)
    yield "uniform", uniform
    for hot in range(4):
        keys = [hot] * 190 + [(hot + 1 + i % 3) % 4 for i in range(10)]
        rng.shuffle(keys)
        yield f"hot-{hot}", keys
    yield "bursts", [i // 25 % 4 for i in range(200)]
    yield "court", inputs()


def run(*args):
    return subprocess.run(args, cwd=ROOT, stdout=subprocess.PIPE, check=True, timeout=180).stdout


def build(folder):
    bins = {}
    for kind, suffix, count in [("shared", "", 1), ("split", "-split", 3),
                                ("generic", "-generic", 0)]:
        src = HERE / f"trace{suffix}.s"
        for backend in (["native", "llvm"] if count else ["native"]):
            name = f"{kind}-{backend}"
            binary = folder / name
            start = time.perf_counter()
            report = json.loads(run(S3, backend, "--strict", "--report", src, "-o", binary))
            key = "llvm_kernels" if backend == "llvm" else "rust_kernels"
            if (not report["accepted"] or not report["strict"] or report["mode"] != backend
                    or report[key] != count or report["rust_maps"] != int(count == 0)):
                raise SystemExit(f"Unexpected specialization: {report}")
            print(name, "build seconds", round(time.perf_counter() - start, 3),
                  "bytes", binary.stat().st_size, flush=True)
            bins[name] = binary
    rust = folder / "rust"
    start = time.perf_counter()
    run("rustc", "--edition=2021", "-O", "-Ctarget-cpu=native", HERE / "trace.rs", "-o", rust)
    print("rust build seconds", round(time.perf_counter() - start, 3), "bytes", rust.stat().st_size)
    bins["rust"] = rust
    return bins


def expected(n, keys, every):
    offset = 0
    rows = []
    for i, key in enumerate(keys):
        offset += (3, 5, 7, 11)[key]
        if every or i == len(keys) - 1:
            rows.append("\n " + " ".join(str(offset + j) for j in range(n)))
    return "".join(rows).encode()


def check(bins):
    for n in (0, 1, 7, 8, 31, 64, 1024, 4096):
        # Verify each transition on a short log even at the largest width.
        keys = [0, 2, 3, 1, 3, 3, 0, 1]
        want = expected(n, keys, True)
        args = [str(n), " ".join(map(str, keys)), "all"]
        for name, binary in bins.items():
            if run(binary, *args) != want:
                raise SystemExit(f"Transition mismatch: {name} width {n}")
    for label, keys in traces():
        want = expected(7, keys, True)
        args = ["7", " ".join(map(str, keys)), "all"]
        for name, binary in bins.items():
            if run(binary, *args) != want:
                raise SystemExit(f"Trace mismatch: {name} {label}")
    # Instrument a separate run so trace I/O stays out of the timing samples.
    keys = inputs()
    for name, binary in bins.items():
        if name.startswith(("shared-", "split-")):
            proc = subprocess.run([binary, "31", " ".join(map(str, keys)), "last"],
                                  cwd=ROOT, env={**os.environ, "S_FORKS": "1"},
                                  capture_output=True, check=True, timeout=180)
            marker = b"LLVM kernel" if name.endswith("llvm") else b"native kernel"
            if (proc.stderr.count(marker) != len(keys)
                    or proc.stdout != expected(31, keys, False)):
                raise SystemExit(f"Expected one kernel per map: {name}")
    print("Every intermediate list matched across six builds and dispatch counts passed")


def measure(bins, repeats):
    for label, keys in traces():
        print(label, dict(sorted(Counter(keys).items())), flush=True)
        for n in (0, 1, 7, 8, 31, 64, 1024, 4096):
            args = [str(n), " ".join(map(str, keys)), "last"]
            want = expected(n, keys, False)
            times = {name: [] for name in bins}
            names = list(bins)
            for i in range(repeats):
                for name in names[i % len(names):] + names[:i % len(names)]:
                    start = time.perf_counter_ns()
                    result = run(bins[name], *args)
                    times[name].append((time.perf_counter_ns() - start) / 1e6)
                    if result != want:
                        raise SystemExit(f"Final list mismatch: {name} {label} {n}")
            for name, group in times.items():
                print(json.dumps(dict(trace=label, width=n, backend=name,
                                      median_ms=statistics.median(group),
                                      p95_ms=sorted(group)[math.ceil(.95 * repeats) - 1],
                                      samples_ms=group)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repeats", type=int, default=0, help="timed processes per case")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
        binaries = build(Path(tmp))
        check(binaries)
        if options.repeats > 0:
            measure(binaries, options.repeats)
