"""Linux. Compare unit remainder on identical fresh inputs, excluding copies and builds."""
import ctypes as c
import math
import os
from pathlib import Path
import random
import statistics
import struct
import subprocess
import sys
import time

root = Path(__file__).resolve().parents[2]
out = root / "target/unit-rem"
out.mkdir(exist_ok=True, parents=True)
s3 = os.environ.get("S3", root / "target/release/s3")


def run(*cmd):
    subprocess.run(cmd, cwd=root, check=True)


run(s3, "llvm", "--strict", "tools/llvm/unit-rem.s", "-o", out / "unit.ll")
run("rustc", "-O", "-C", "target-cpu=native", "--crate-type=cdylib",
    "tools/parity/unit_rem.rs", "-o", out / "rust.so")
kernels = {"Rust": c.CDLL(str(out / "rust.so")).rust_map}
# Optional third lane uses the IR saved from an earlier compiler.
for name, ir in [("Slang", out / "unit.ll"), *([("before", Path(sys.argv[1]).resolve())] if len(sys.argv) > 1 else [])]:
    obj = out / (name + ".o")
    lib = out / (name + ".so")
    run(sys.executable, "cli/src/llvm.py", ir, obj)
    run("cc", "-shared", obj, "-lm", "-o", lib)
    kernels[name] = c.CDLL(str(lib)).s3_map_0

for kernel in kernels.values():
    kernel.argtypes = [c.POINTER(c.c_double), c.c_size_t]
    kernel.restype = None

rng = random.Random(1729)
special = [0., -0., 1., -1., 5e-324, -5e-324, 2.**53, -2.**53,
           math.inf, -math.inf, math.nan]
special.extend(struct.unpack("d", rng.randbytes(8))[0] for _ in range(8192))
reference = None
for name, kernel in kernels.items():
    a = (c.c_double * len(special))(*special)
    kernel(a, len(a))
    if reference is None:
        reference = a
    for i, (x, y) in enumerate(zip(reference, a)):
        if not (math.isnan(x) and math.isnan(y)) and struct.pack("d", x) != struct.pack("d", y):
            raise SystemExit(f"{name} mismatch at {special[i]}: {x} vs {y}")
print(len(special), "values matched including signed zero, treating NaNs as equivalent")
n = 65536
seed = (c.c_double * n)(*(rng.uniform(-2048, 2048) for _ in range(n)))
data = (c.c_double * n)()
times = {key: [] for key in kernels}
order = list(kernels)
for i in range(66):
    order = order[1:] + order[:1]
    for key in order:
        c.memmove(data, seed, c.sizeof(data))
        start = time.perf_counter_ns()
        kernels[key](data, n)
        elapsed = time.perf_counter_ns() - start
        if i >= 6:
            times[key].append(elapsed / n)
for key, values in times.items():
    print(key, round(statistics.median(values), 3), "median ns/value")
