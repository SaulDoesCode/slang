"""Exercise 993 reachable weighted states with 31 distinct first bytes."""
from bench_wide import ROOT, OUT, S3
import os
import subprocess
from struct import unpack_from
from statistics import median
from time import perf_counter


def source(unique=False, distinct=False):
    labels = bytes(range(31)).hex()
    states = 993
    period = states if distinct else (31 if unique else 2)
    rows = [
        ([labels] * 32 + ["{}"] * 961, "labels"),
        ([31 * i for i in range(32)] + [0] * 961, "bases"),
        (range(1, states), "edges"),
        ([0] * states, "failure"),
        ([1] * states, "stops"),
        ([-3 * (i % period) for i in range(states)], "weights"),
    ]
    if unique:
        # Distinguish leaves by their own weight and the weight reached
        # on zero. Byte one goes to the only state with a hit delta.
        rows[0][0][32:] = ["0001"] * 961
        rows[1][0][32:] = [992 + 2 * i for i in range(961)]
        rows[2] = (list(range(1, states)) + [v for i in range(961)
                   for v in (1 + i // 31, 992)], "edges")
    template = (ROOT / "examples/byte-score.s").read_text().split("input <_")[1]
    tables = "".join(" ".join(map(str, xs)) + f" {key} \\l\n" for xs, key in rows)
    return tables + "input <_" + template.replace("state~ 3 ==", "state~ 992 ==")


def verify(image, states, unique, distinct):
    period = 993 if distinct else (31 if unique else 2)
    # Walk every original edge, including the default column. Derive the
    # quotient from the ELF itself and require consistent destinations.
    table = image.read_bytes()[125:]
    mapping = {0: 0}
    for state in range(993):
        row = mapping[state]
        pair = unpack_from("<ii", table, 256 + 64 * states + 8 * row)
        assert pair == (int(state == 992), -3 * (state % period))
        for byte in range(256):
            target = (31 * state if state < 32 else 0) + byte + 1 if byte < 31 else 0
            if unique and state >= 32 and byte < 2:
                target = 992 if byte else 1 + (state - 32) // 31
            col = table[byte]
            assert col < 32
            word, = unpack_from("<H", table, 256 + 64 * row + 2 * col)
            dest = word & 32767
            assert dest < states and mapping.setdefault(target, dest) == dest
            assert bool(word & 32768) == bool(target == 992 or target % period)
    assert set(mapping.values()) == set(range(states))


def build(src, image, states, unique, distinct=False):
    src.write_text(source(unique, distinct))
    times = []
    for _ in range(3):
        start = perf_counter()
        subprocess.run([S3, "standalone", src, "-o", image], check=True)
        times.append(perf_counter() - start)
    verify(image, states, unique, distinct)
    if stages := os.getenv("WALK_STAGES"):
        staged = image.with_suffix(".staged")
        subprocess.run([S3, "standalone", "--stages", stages, src, "-o", staged], check=True)
        assert staged.read_bytes() == image.read_bytes()
    print(f"{states} rows, {image.stat().st_size} bytes, median build {median(times):.3f}s", flush=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    src, image, runner = [OUT / name for name in ("compact.s", "packed", "bench-compact")]
    states = 993 if os.getenv("WALK_BASELINE") else int(os.getenv("WALK_ROWS", "6"))
    build(src, image, states, False)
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
    build(src, image, 993, True)
    assert subprocess.check_output([image], input=data) == subprocess.check_output([S3, "run", src], input=data)

    # More than 64 distinct weights retain an explicit absence guard.
    if not os.getenv("WALK_BASELINE") and not os.getenv("WALK_ROWS"):
        build(src, image, 993, False, distinct=True)
        for line in (data, b"00001e1eff00\n", b"ff\n"):
            assert subprocess.check_output([image], input=line) == subprocess.check_output(
                [S3, "run", src], input=line)
