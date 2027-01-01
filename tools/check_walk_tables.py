"""Compare the complete byte classifier and every transition in a slangc ELF."""
from pathlib import Path
from random import Random
from statistics import median
from subprocess import check_output, run
from time import perf_counter
import argparse

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("compiler", type=Path)
parser.add_argument("--s3", type=Path, default=root / "target/release/s3")
parser.add_argument("--plan", type=Path, help="also compare the standalone walk-plan stage")
parser.add_argument("--before", type=Path, help="measure compilation against this slangc")
args = parser.parse_args()
compiler = args.compiler.resolve()
template = (root / "examples/byte-stream.s").read_text()
rng = Random(491)


def line(values):
    return " ".join(map(str, values))


def graph(rows, parents, stops):
    bases, edges, labels = [], [], []
    used = set()
    for row in rows:
        bases.append(len(edges))
        labels.append("{" + bytes(x for x, _ in row).hex() + "}")
        edges.extend(y for _, y in row)
        used.update(x for x, _ in row)
    body = "".join(f"{line(values)} {name} \\l\n" for values, name in
                   [(labels, "labels"), (bases, "bases"), (edges or [0], "edges"),
                    (parents, "failure"), (stops, "stops")])
    src = (body + template[template.index("input <_"):]).encode()
    fields = [line(int(i in used) for i in range(256)), line(parents), line(stops)]
    fields.extend(line([len(row), *(v for pair in row for v in pair)]) for row in rows)
    return src, ("\n".join(fields) + "\n").encode()


def compile_walk(tool, src):
    return check_output([tool], input=src, env={"PATH": ""}, timeout=10)


def compare(rows, parents, stops):
    src, data = graph(rows, parents, stops)
    text = check_output([args.s3, "run", root / "core/src/bend/walk.s"], input=data, timeout=15)
    if args.plan:
        assert check_output([args.plan], input=data, env={"PATH": ""}, timeout=10) == text
    words = text.split()
    classes = bytes(map(int, words[:256]))
    width = int(words[256])
    queue = list(map(int, words[257:257+len(rows)]))
    assert sorted(queue) == list(range(len(rows))) and queue[0] == 0
    rank = {state: i for i, state in enumerate(queue)}
    assert all(rank[parents[i]] < rank[i] for i in queue[1:])
    cells = [int.from_bytes(bytes.fromhex(w.decode()), "little") for w in words[257+len(rows):]]
    assert len(cells) == width * len(rows)
    assert all((cell & 0x7fff) < len(rows) for cell in cells)
    if len(rows) <= 128:
        packed = bytes((cell & 127) | ((cell >> 15) << 7) for cell in cells)
    else:
        packed = b"".join(cell.to_bytes(2, "little") for cell in cells)
    # Locate both actual RIP-relative table references, independent of ELF layout.
    image = compile_walk(compiler, src)
    def address(at):
        return at + 7 + int.from_bytes(image[at+3:at+7], "little", signed=True)
    start = image.index(bytes.fromhex("4c 8d 15"), image.index(classes + packed) + 256 + len(packed))
    assert image[address(start):address(start)+256] == classes
    table = address(image.index(bytes.fromhex("4c 8d 15"), start+7))
    assert table == address(start)+256 and image[table:table+len(packed)] == packed
    # Resolve independently in byte space so a shared planner error is visible.
    resolved = {}
    for state in queue:
        destinations = resolved[parents[state]].copy() if state else [0]*256
        for byte, dest in reversed(rows[state]):
            destinations[byte] = dest
        resolved[state] = destinations
        for byte, column in enumerate(classes):
            dest = destinations[byte]
            assert cells[state*width+column] == dest + 32768*stops[dest]
    return src


def time_build(src, states):
    tools = [args.before.resolve(), compiler]
    times = {tool: [] for tool in tools}
    for trial in range(14):
        for tool in tools:
            start = perf_counter()
            image = compile_walk(tool, src)
            elapsed = (perf_counter()-start)*1000
            assert image.startswith(b"\x7fELF")
            if trial >= 3:
                times[tool].append(elapsed)
        tools.reverse()
    print(f"{states} states, source to ELF, ms", *(round(median(t), 3) for t in times.values()))


for size in range(257):
    order = [0] + rng.sample(range(1, 8), 7)
    parents = [0]*8
    for i, child in enumerate(order[1:], 1):
        parents[child] = rng.choice(order[:i])
    rows = [[] for _ in parents]
    for byte in rng.sample(range(256), size):
        rng.choice(rows).append((byte, rng.randrange(8)))
    if size:
        byte = next(row[0][0] for row in rows if row)
        rows[0][:0] = [(byte, 1), (byte, 2)]
        rows[order[1]].insert(0, (byte, 0))
    compare(rows, parents, [rng.randrange(2) for _ in parents])
# Exercise the low byte, the high byte and the stop bit independently.
for n in (129, 256, 257, 1024):
    rows = [[(97, n-1), (98, 128), (98, 0)]] + [[] for _ in range(n-1)]
    rows[-1] = [(97, 0), (255, n-2)]
    compare(rows, [0, *range(2, n), 0], [int(i % 3 == 0) for i in range(n)])

for n in (8, 64, 128):
    parents = [0, *range(2, n), 0]
    rows = [[(97, n-1), (98, 1)]] + [[] for _ in range(n-1)]
    src = compare(rows, parents, [0]*(n-1)+[1])
    if args.before:
        time_build(src, n)
    for cycle in ([0, 1, *parents[2:]], parents[:-1] + [1]):
        broken, data = graph(rows, cycle, [0]*n)
        p = run([compiler], input=broken, capture_output=True, timeout=10)
        assert p.returncode == 2 and not p.stdout and p.stderr
        for command in [[args.s3, "run", root / "core/src/bend/walk.s"]] + (
                [[args.plan]] if args.plan else []):
            assert run(command, input=data, capture_output=True, timeout=10).returncode == 2
print("All 257 alphabet sizes, byte and word tables, reversed parents, stop bits, duplicate edges and cycles passed")
