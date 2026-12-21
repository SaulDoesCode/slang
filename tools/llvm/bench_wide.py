"""Measure the same chain with different alphabets and row representations."""
from pathlib import Path
import subprocess
import os
from time import perf_counter
from statistics import median

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "target/bench-wide"
S3 = os.getenv("S3", str(ROOT / "target/release/s3"))


def source(width, states, weighted, mixed=False):
    # Zero advances one state, then self-loops. Every other byte resets.
    labels = bytes(range(width if width == 256 else width - 1))
    cols = len(labels)
    rows = [
        ([labels.hex()] + ["00"] * (states - 1), "labels"),
        ([0] + list(range(cols, cols + states - 1)), "bases"),
        ([1] + [0] * (cols - 1) + list(range(2, states)) + [states - 1], "edges"),
        ([0] * states, "failure"),
        ([0] * (states - 1) + [1], "stops"),
    ]
    if weighted:
        rows.append(([0] * (states - 1) + [-3], "weights"))
    if mixed:
        assert weighted and width == 256 and states % 2 == 0
        # Inherit a root mapping every input byte to a state. Odd states
        # score -3 and only the last state also increments the first total.
        mask = [i % 2 for i in range(states)]
        rows = [
            ([labels.hex()] + ["{}"] * (states - 1), "labels"),
            ([0] * states, "bases"),
            ([i % states for i in range(256)], "edges"),
            ([0] * states, "failure"),
            (mask, "stops"),
            ([-3 * bit for bit in mask], "weights"),
        ]
    name = "byte-score" if weighted else "byte-count"
    template = (ROOT / f"examples/{name}.s").read_text().split("input <_")[1]
    tables = "".join(" ".join(map(str, xs)) + f" {key} \\l\n" for xs, key in rows)
    return tables + "input <_" + template.replace("state~ 3 ==", f"state~ {states - 1} ==")


def bench(width, states, weighted, mixed=False):
    src, image, runner = [OUT / name for name in ("chain.s", "image", "runner")]
    src.write_text(source(width, states, weighted, mixed))
    sizes = 256 + 2 * states * width + (8 * states if weighted else 0)
    times = []
    for _ in range(3):
        start = perf_counter()
        subprocess.run([S3, "standalone", src, "-o", image], check=True)
        times.append(1000 * (perf_counter() - start))
    offsets = not weighted and (states - 1) * width < 32768
    mode = "weights" if weighted else "tally"
    args = ["rustc", "-O", "--cfg", mode, "--cfg", "wide"]
    if mixed:
        args.extend(["--cfg", "mixed"])
    if weighted and os.getenv("WALK_BASELINE"):
        args.extend(["--cfg", "sparse_weights"])
    if not offsets and not weighted:
        args.extend(["--cfg", "ids"])
    print(f"{width} columns, {states} states, {mode}, {sizes} bytes, compile {median(times):.2f} ms", flush=True)
    subprocess.run([*args, "tools/llvm/bench_walk.rs", "-o", runner], cwd=ROOT,
                   env=dict(os.environ, WALK_WIDTH=str(width)), check=True)
    subprocess.run([runner, image, str(width), str(states)], check=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for shape in [(4, 4), (17, 4), (256, 128), (256, 129)]:
        for weighted in (False, True):
            bench(*shape, weighted)
    for states in (4, 128, 256):
        bench(256, states, True, mixed=True)
