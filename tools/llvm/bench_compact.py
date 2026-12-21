"""Exercise 993 reachable weighted states with 31 distinct first bytes."""
from bench_wide import ROOT, OUT, S3
import os
import subprocess


def source():
    labels = bytes(range(31)).hex()
    states = 993
    rows = [
        ([labels] * 32 + ["{}"] * 961, "labels"),
        ([31 * i for i in range(32)] + [0] * 961, "bases"),
        (range(1, states), "edges"),
        ([0] * states, "failure"),
        ([1] * states, "stops"),
        ([-3 * (i % 2) for i in range(states)], "weights"),
    ]
    template = (ROOT / "examples/byte-score.s").read_text().split("input <_")[1]
    tables = "".join(" ".join(map(str, xs)) + f" {key} \\l\n" for xs, key in rows)
    return tables + "input <_" + template.replace("state~ 3 ==", "state~ 992 ==")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    src, image, runner = [OUT / name for name in ("compact.s", "packed", "bench-compact")]
    src.write_text(source())
    subprocess.run([S3, "standalone", src, "-o", image], check=True)
    states = 993 if os.getenv("WALK_BASELINE") else 34
    print(f"{states} rows, {image.stat().st_size} bytes in executable", flush=True)
    subprocess.run(["rustc", "-O", "--cfg", "wide", "--cfg", "weights", "--cfg", "compact",
                    "tools/llvm/bench_walk.rs", "-o", runner], cwd=ROOT,
                   env=dict(os.environ, WALK_WIDTH="32"), check=True)
    subprocess.run([runner, image, "32", str(states)], check=True)
    # Exercise remapping of the original initial state, including leaf IDs.
    for start in (0, 31, 991, 992):
        src.write_text(source().replace("0 state#", f"{start} state#"))
        subprocess.run([S3, "standalone", src, "-o", image], check=True)
        data = b"1e1e001e01ff1e1e\n"
        expected = subprocess.check_output([S3, "run", src], input=data)
        assert subprocess.check_output([image], input=data) == expected
