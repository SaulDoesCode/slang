"""Compare runtime input rows against the interpreter and independent stores."""
import os
from pathlib import Path
from random import Random
from subprocess import PIPE, Popen, check_output, run
from tempfile import TemporaryDirectory

from native_unit import EMPTY, ROOT, S3
from walk_bytes import assemble


def build(root, src):
    image = root / "native"
    run([S3, "standalone", "--i32-input", src, "-o", image], env=EMPTY, check=True)
    assert assemble("fields", True, True) in image.read_bytes()
    if stages := os.getenv("WALK_STAGES"):
        staged = root / "staged"
        run([S3, "standalone", "--stages", stages, "--i32-input", src, "-o", staged],
            env=EMPTY, check=True)
        assert image.read_bytes() == staged.read_bytes()
    return image


def compare(image, src, data):
    native = check_output([image], input=data, env=EMPTY)
    assert native == check_output([S3, "run", src], input=data), data[:120]
    return native


def stream(root):
    src = ROOT / "examples/standalone-successors.s"
    image = build(root, src)
    # Use the original graph reader as a second Slang oracle. It stores
    # all rows before projection, while the executable reuses one slot.
    walk = (ROOT / "core/src/bend/walk.s").read_text()
    reader = walk[walk.index("{ r_line <_"):walk.index("} readrow$") + len("} readrow$")]
    oracle = root / "graph.s"
    oracle.write_text("""{ 2 <-- } bad$
widthline <_ widthline~ width#
choices <_ {~choices~} columns /l columns count #l
columns result lcopy
""" + reader + """
count~ readrow &&&
{ graph n~ text [l] {~text~} row /l
  columns n~ col [l] row {~col~} item [l]
  {~item~} result n~ l= } project$
count~ project &&&
result packed l/ {~packed~} >
""")
    rng = Random(71)
    for width in range(1, 257):
        n = 13
        cols = [rng.randrange(width) for _ in range(n)]
        rows = [[rng.randrange(n) for _ in range(width)] for _ in range(n)]
        data = ("\n".join(" ".join(map(str, row)) for row in [cols, *rows]) + "\n").encode()
        result = compare(image, src, data)
        assert result == check_output([S3, "run", oracle], input=f"{width}\n".encode() + data)
        assert result.split() == [str(row[c]).encode() for row, c in zip(rows, cols)]
    print(f"{image.stat().st_size} bytes, streamed rows match walk.s across all 256 widths")
    data = b"0 " * 32768 + b"\n" + b"-8\n" * 32768
    assert check_output([image], input=data) == b"\n" + b" -8" * 32768
    print("32,768 successive rows verified")
    # Leave the writer open. A reader that waits for EOF will time out.
    with Popen([image], stdin=PIPE, stdout=PIPE, env=EMPTY) as child:
        try:
            for part in (b"1 0 -1\n2 ", b"4\n-", b"7\n6 1", b"9\n"):
                child.stdin.write(part)
                child.stdin.flush()
            assert child.wait(timeout=5) == 0
            assert child.stdout.read() == b"\n 4 -7 19"
        finally:
            if child.poll() is None:
                child.kill()


def retained(root):
    source = (ROOT / "examples/standalone-graph.s").read_text()
    src = root / "retained.s"
    rng = Random(752)
    widths = (1, 2, 3, 4, 7, 16, 31, 64, 128, 255, 256)
    for width in widths:
        src.write_text(source.replace("3 width#", f"{width} width#")
                       .replace("{0 0 0}", "{" + " ".join(["0"] * width) + "}"))
        image = build(root, src)
        for n in (1, 9, 37):
            rows = [[rng.randrange(-2**31, 2**31) for _ in range(width)] for _ in range(n)]
            states = [rng.randrange(-n, n) for _ in range(n)]
            cols = [rng.randrange(-width, width) for _ in range(n)]
            data = ("\n".join(" ".join(map(str, row)) for row in [states, cols, *rows]) + "\n").encode()
            result = compare(image, src, data)
            assert result.split() == [str(rows[i][j]).encode() for i, j in zip(states, cols)]
        if width == 3:
            print(f"{image.stat().st_size} bytes for the retained graph example")
    # The 256-column form can hold exactly 2048 rows. Check every row's
    # first value in reverse order and reject one extra row before input.
    order = " ".join(map(str, reversed(range(2048))))
    rows = "".join(f"{i}" + " 0" * 255 + "\n" for i in range(2048))
    data = (order + "\n" + "0 " * 2048 + "\n" + rows).encode()
    assert check_output([image], input=data).split() == order.encode().split()
    over = run([image], input=b"0\n" + b"0 " * 2049 + b"\n", capture_output=True)
    assert over.returncode == 2 and not over.stdout
    print(f"{3 * len(widths)} retained graph cases, 524,288 cells, oversize rejected")


def runtime_width(root):
    src = ROOT / "examples/standalone-width.s"
    image = build(root, src)
    rng = Random(307)
    for width in range(1, 257):
        n = 11
        rows = [[rng.randrange(-2**31, 2**31) for _ in range(width)] for _ in range(n)]
        states = [rng.randrange(-n, n) for _ in range(n)]
        cols = [rng.randrange(-width, width) for _ in range(n)]
        states[:3] = [n, -n-1, -n]
        cols[3:6] = [width, -width-1, -width]
        data = ("\n".join(" ".join(map(str, r)) for r in [[width], states, cols, *rows]) + "\n").encode()
        result = compare(image, src, data)
        assert result.split() == [
            str(rows[i][j] if -n <= i < n and -width <= j < width else -1).encode()
            for i, j in zip(states, cols)
        ]
    data = b"256\n" + b"-1 " * 2048 + b"\n" + b"-1 " * 2048 + b"\n"
    rows = (b"0 " * 255 + b"7\n") * 2048
    assert check_output([image], input=data + rows) == b"\n" + b" 7" * 2048
    for bad in [b"0", b"257", b"-1", b"65536", b"1 2", b""]:
        result = run([image], input=bad + b"\n0\n0\n", capture_output=True)
        assert result.returncode == 2 and not result.stdout
    over = run([image], input=b"256\n0\n" + b"0 " * 2049 + b"\n", capture_output=True)
    assert over.returncode == 2 and not over.stdout
    print(f"{image.stat().st_size} bytes, one image matched all 256 runtime widths and the cell limit")


def heads(root, name="heads"):
    src = ROOT / f"examples/standalone-{name}.s"
    image = build(root, src)
    rng = Random(610)
    for width in range(1, 257):
        n = 13
        cols = [rng.randrange(-width, width) for _ in range(n)]
        rows = [[rng.randrange(n) for _ in range(width)] for _ in range(n)]
        expected = [-1] * n
        siblings = []
        for state, (row, col) in enumerate(zip(rows, cols)):
            siblings.append(expected[row[col]])
            expected[row[col]] = state
        inputs = [[width], cols, *rows]
        if name in ("probe", "groups"):
            keys = [rng.choice([-2147483648, -7, 0, 1, 2147483647]) for _ in rows]
            inputs.insert(1, keys)
            queries = keys
            if name == "groups":
                queries = [rng.choice(keys + [99]) for _ in rows]
                inputs.insert(2, queries)
                # Force a long collision chain on alternate widths.
                if width % 2 == 0:
                    for row, col in zip(rows, cols):
                        row[col] = 0

            # Independent oracle. Scan each bucket in reverse insertion order.
            buckets = [row[col] for row, col in zip(rows, cols)]
            expected = []
            for bucket, key in zip(buckets, queries):
                newest = [i for i in reversed(range(n)) if buckets[i] == bucket]
                if name == "probe":
                    newest = newest[:2]
                expected.append(next((i for i in newest if keys[i] == key), -1))
        elif name == "chains":
            expected = siblings
        elif name == "links":
            expected = [siblings[expected[row[col]]] for row, col in zip(rows, cols)]
        data = ("\n".join(" ".join(map(str, r)) for r in inputs) + "\n").encode()
        assert list(map(int, compare(image, src, data).split())) == expected
    # Exercise the last cell in every list and overwrite the same head repeatedly.
    n = 32768
    data = b"1\n" + b"0 " * n + b"\n" + b"32767\n" * n
    if name == "groups":
        # Traverse every link to find the oldest key and to prove a miss.
        keys = b"7 " + b"8 " * (n - 1)
        queries = b"7 9 " + b"8 " * (n - 2)
        data = b"1\n" + keys + b"\n" + queries + b"\n" + data[2:]
        expected = [0, -1] + [n - 1] * (n - 2)
    elif name == "probe":
        data = b"1\n" + b"4 5 " * (n // 2) + b"\n" + data[2:]
        expected = [n - 2, n - 1] * (n // 2)
    elif name == "links":
        expected = [n - 2] * n
    elif name == "chains":
        expected = range(-1, n - 1)
    else:
        expected = [-1] * (n - 1) + [n - 1]
    assert list(map(int, check_output([image], input=data).split())) == list(expected)
    print(f"{image.stat().st_size} bytes, graph {name} matched across 256 widths and 32,768 states")


def scan_diagnostic(root):
    src = root / "diagnostic.s"
    image = root / "report"
    source = (ROOT / "examples/byte-count.s").read_text()
    src.write_text(source.replace("{pos~ prev#", "{ {bad input} > argc~ <-- } bad$\n{pos~ prev#")
                   .replace("1 <--! //", "bad.! //"))
    args = [src, "-o", image]
    run([S3, "standalone", *args], env=EMPTY, check=True)
    seed = image.read_bytes()
    if previous := os.getenv("PREVIOUS_STAGES"):
        stale = run([S3, "standalone", "--stages", previous, *args], env=EMPTY, capture_output=True)
        assert stale.returncode and b"incompatible ELF stage" in stale.stderr
        assert image.read_bytes() == seed
    if stages := os.getenv("WALK_STAGES"):
        run([S3, "standalone", "--stages", stages, *args], env=EMPTY, check=True)
        assert image.read_bytes() == seed
    for argc in (0, 2, 255, 256, 257):
        for line in (b"zz\n", b"616261\n"):
            argv = ["arg"] * argc
            ref = run([S3, "run", src, *argv], input=line, capture_output=True)
            got = run([image, *argv], input=line, env=EMPTY, capture_output=True)
            assert (got.stdout, got.returncode) == (ref.stdout, ref.returncode)
    print("Scan diagnostic and status matched through argument-count wraparound")


def main(root):
    scan_diagnostic(root)
    heads(root)
    heads(root, "chains")
    heads(root, "links")
    heads(root, "probe")
    heads(root, "groups")
    runtime_width(root)
    retained(root)
    stream(root)
    src = ROOT / "examples/standalone-columns.s"
    image = build(root, src)
    rng = Random(3208)
    for case in range(256):
        row = list(range(case % 32))
        indices = [rng.randrange(-35, 36) for _ in range(rng.randrange(64))]
        values = [rng.randrange(-2**31, 2**31) for _ in range(rng.randrange(64))]
        data = "\n".join(" ".join(map(str, xs)) for xs in (indices, values, row)).encode()
        for k, i in enumerate(indices):
            if -len(row) <= i < len(row):
                row[i] = values[k] if k < len(values) else 0
        assert compare(image, src, data) == ("\n " + " ".join(map(str, row))).encode()
    print(f"{image.stat().st_size} bytes, 256 indexed update cases")

    # Exercise every frame slot with count and payload at different offsets.
    src = root / "slot.s"
    lines = "".join(f"line{i} <_ " for i in range(8))
    data = "\n".join(" ".join(str(i * 10 + j) for j in range(i + 1)) for i in range(8))
    for i in range(8):
        src.write_text(lines + f"{{~line{i}~}} row /l row packed l/ {{~packed~}} >")
        compare(build(root, src), src, data.encode())
    print("All eight input slots matched Slang")


if __name__ == "__main__":
    with TemporaryDirectory() as directory:
        main(Path(directory))
