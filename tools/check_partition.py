"""Compare ordinary Slang grouping with first-seen IDs and the refinement ELF."""
import os
from statistics import median
from time import perf_counter
from pathlib import Path
from random import Random
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
source = root / "examples/standalone-partition.s"
rng = Random(731)
compiler = os.environ.get("SLANGC")


def build_partition(program, output):
    if not compiler:
        check_call([s3, "standalone", "--i32-input", program, "-o", output])
        return
    elf = check_output([Path(compiler).resolve()], input=program.read_bytes(),
                       cwd=root / "core", env={"PATH": ""}, timeout=10)
    assert elf.startswith(b"\x7fELF")
    output.write_bytes(elf)
    output.chmod(0o700)


def compare(rows):
    text = [str(len(rows[0])), " ".join(map(str, range(len(rows))))]
    text.extend(" ".join(map(str, row)) for row in rows)
    data = ("\n".join(text) + "\n").encode()
    first = {}
    expected = [first.setdefault(row, len(first)) for row in rows]
    if len(rows[0]) == 2:
        # Self loops cannot split a weight class. The specialized stage
        # must therefore return precisely the dense signed-pair IDs.
        columns = [" ".join(map(str, values)) for values in zip(*rows)]
        request = ["refine", "1", *columns, *map(str, range(len(rows)))]
        payload = ("\n".join(request) + "\n").encode()
        assert list(map(int, check_output([stage], input=payload).split())) == expected
    for cmd in ([s3, "run", source], [image]):
        result = list(map(int, check_output(cmd, input=data, timeout=5).split()))
        assert result == expected, (cmd, rows, result, expected)


def replay(weights, edges, *, fallback=False):
    """Supply successive keys to the ordinary ELF and compare every ID.

    Python drives the rounds so a failure identifies the precise partition.
    Production graph traversal and the work limit still live in Slang.
    """
    count = len(edges)
    width = len(edges[0])
    columns = [" ".join(map(str, values)) for values in zip(*weights)]
    graph = ["refine", str(width), *columns]
    graph.extend(" ".join(map(str, row)) for row in edges)
    payload = ("\n".join(graph) + "\n").encode()
    reference = list(map(int, check_output([stage], input=payload, timeout=5).split()))
    if not fallback:
        walk = root / "core/src/bend/walk.s"
        interpreted = check_output([s3, "run", walk], input=payload, timeout=20)
        assert list(map(int, interpreted.split())) == reference

    def partition(rows):
        lines = [str(len(rows[0])), " ".join(map(str, range(count)))]
        lines.extend(" ".join(map(str, row)) for row in rows)
        data = ("\n".join(lines) + "\n").encode()
        result = list(map(int, check_output([image], input=data, timeout=5).split()))
        first = {}
        assert result == [first.setdefault(row, len(first)) for row in rows]
        return result

    labels = partition(weights)
    budget = 1 << 20
    cost = count * width
    used_raw = False
    while 1 < len(set(labels)) < count:
        keys = [(group, *(labels[t] for t in row)) for group, row in zip(labels, edges)]
        updated = partition(keys)
        if updated == labels:
            break
        labels = updated
        budget -= cost
        if budget < cost:
            labels = partition([(group, *row) for group, row in zip(labels, edges)])
            used_raw = True
            break
    assert labels == reference and used_raw == fallback
    if fallback:
        assert labels == list(range(count))


with TemporaryDirectory() as directory:
    image = Path(directory) / "partition"
    if compiler:
        stage = Path(compiler).resolve().with_name("walk-refine")
    else:
        stage = Path(directory) / "stages" / "walk-refine"
        check_call([s3, "stages", "--refine", "-o", stage.parent])
    build_partition(source, image)
    for width in [1, 2, 3, 16, 255, 256]:
        keys = [(0,) * (width - 1) + (n,) for n in [-2147483648, -1, 0, 1, 2147483647]]
        rows = keys + rng.choices(keys, k=27) + keys
        compare(rows)
        compare([row[::-1] for row in rows])
    compare([(1, 2)])
    compare([(1, 2)] * 35)
    pairs = [(rng.randint(-9, 9), rng.randint(-7, 7)) for _ in range(700)]
    compare(pairs)
    compare([(a, b) for a in [-2147483648, 2147483647, -1, 0] for b in range(3)] * 3)
    # Twin chains converge recursively. Reversing columns changes the
    # signature even for the same multiset of successor classes.
    for width in [1, 2, 31, 255]:
        weights = [(-7, int(i % 8 == 7)) for i in range(32)]
        edges = [[min(i + 1, i | 7)] * width for i in range(32)]
        replay(weights, edges)
    replay([(1, 0)] * 4 + [(0, -1), (-1, 0)],
           [[2, 3], [3, 2], [4, 5], [5, 4], [4, 4], [5, 5]])
    replay([(0, int(i % 1024 == 1023)) for i in range(2048)],
           [[min(i + 1, i | 1023)] * 8 for i in range(2048)], fallback=True)
    print("Recursive splits, ordered transitions and exact fallback after 64 rounds passed")
    # A wrong hash can still give the right grouping. Observe the bucket
    # heads directly, including negative numerators and signed extremes.
    formula = "{~first~} 257 * =~ {~second~} + =~ {~last~} + =~ count~ %"
    template = source.read_text()
    assert formula in template
    variant = Path(directory) / "variant.s"
    baseline = Path(directory) / "baseline"
    for expr, hash_of in [
        (formula, lambda a, b: 257 * a + 2 * b),
        ("{~first~} -19 * =~ {~last~} + =~ count~ %", lambda a, b: -19 * a + b),
        ("{~first~} count~ %", lambda a, b: a),
    ]:
        variant.write_text(template.split("count~ index &&&")[0].replace(formula, expr)
                           + "count~ index &&& heads packed l/ {~packed~} >")
        build_partition(variant, baseline)
        values = [(-2147483648, 2147483647), (2147483647, -2147483648), (-2, 5), (5, -2)]
        values += [(rng.randint(-9999, 9999), rng.randint(-9999, 9999)) for _ in range(43)]
        request = ["2", " ".join(map(str, range(len(values))))]
        heads = [-1] * len(values)
        for i, (a, b) in enumerate(values):
            heads[hash_of(a, b) % len(values)] = i
            request.append(f"{a} {b}")
        for cmd in ([baseline], [s3, "run", variant]):
            result = check_output(cmd, input=("\n".join(request) + "\n").encode())
            assert list(map(int, result.split())) == heads, (cmd, expr)
    variant.write_text(template.replace(formula, "{~first~} count~ %"))
    build_partition(variant, baseline)
    count = 4096
    for layout in ["spread", "shared first", "same ends"]:
        data = ["3", " ".join(map(str, range(count)))]
        for i in range(count):
            key = i % (count // 2)
            first = key if layout == "spread" else 0
            last = 0 if layout == "same ends" else key
            data.append(f"{first} {key} {last}")
        request = ("\n".join(data) + "\n").encode()
        expected = list(range(count // 2)) * 2
        times = {baseline: [], image: []}
        for iteration in range(12):
            for program in ([image, baseline] if iteration % 2 else [baseline, image]):
                start = perf_counter()
                result = check_output([program], input=request, timeout=5)
                elapsed = perf_counter() - start
                assert list(map(int, result.split())) == expected
                if iteration:
                    times[program].append(elapsed * 1000)
        print(f"{layout}: first {median(times[baseline]):.3f} ms, "
              f"mixed {median(times[image]):.3f} ms for {count} rows")
    # The hosted recognizer requires a particular algorithm. A general
    # compiler can also build valid programs that compute other results.
    if compiler:
        print("Direct signed partitions, collision order and bucket heads passed")
        raise SystemExit(0)
    build = [s3, "standalone", "--i32-input"]
    bad = Path(directory) / "bad.s"
    for before, after in [
        ("0 next#", "5 next#"),
        ("next;?", "next:?"),
        ("next;?", "next;? next;?"),
        ("next;?", "{side-effect} >? next;?"),
        ("r_siblings n~ l=", "r_siblings 0 l="),
        ("lookupgroup..", "{surprise} > lookupgroup.."),
        ("-1 latest@", "1 latest@"),
        ("heads bucket~ previous", "heads 0 previous"),
        ("count~ %", "width~ %"),
        ("257 *", "65536 *"),
        ("257 *", "1.5 *"),
    ]:
        assert before in source.read_text()
        bad.write_text(source.read_text().replace(before, after))
        assert run(build + [bad, "-o", image], capture_output=True).returncode != 0, after
    print("Signed rows, ordered collisions, repeated keys and invalid chain mutations passed")
