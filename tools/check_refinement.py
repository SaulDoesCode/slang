"""Compare the same graph through the Slang program and production stage."""
import os
import random
from pathlib import Path
from subprocess import check_call, check_output, run
from statistics import median
from time import perf_counter
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
source = root / "examples/standalone-refine.s"
rng = random.Random(723)


def lines(values):
    return ("\n".join(map(str, values)) + "\n").encode()


def compare(weights, edges, benchmark=False):
    width = len(edges[0])
    columns = [" ".join(map(str, column)) for column in zip(*weights)]
    rows = [" ".join(map(str, row)) + " " for row in edges]
    request = lines(["refine", width, *columns, *rows])
    expected = check_output([stage], input=request, timeout=5)
    assert check_output([native], input=request, timeout=5) == expected
    if benchmark:
        for image in (stage, native):
            times = []
            for _ in range(9):
                start = perf_counter()
                assert check_output([image], input=request, timeout=5) == expected
                times.append(1000 * (perf_counter() - start))
            print(f"{len(weights)} x {width} {image.name} {median(times):.3f} ms")
        return list(map(int, expected.split()))
    actual = check_output([s3, "run", source], input=request, timeout=15)
    assert actual == expected, (weights, edges, actual, expected)


with TemporaryDirectory() as directory:
    folder = Path(directory)
    stage = folder / "walk-refine"
    check_call([s3, "stages", "--refine", "-o", folder])
    native = folder / "loops"
    build = [s3, "standalone"]
    if "LOOP_STAGES" in os.environ:
        build.extend(["--stages", os.environ["LOOP_STAGES"]])
    build.append("--loops")
    check_call([*build, source, "-o", native])
    if "S3_BASELINE" in os.environ:
        expected = native.read_bytes()
        samples = [[], []]
        compilers = [os.environ["S3_BASELINE"], s3]
        for trial in range(10):
            for index in [trial % 2, 1 - trial % 2]:
                start = perf_counter()
                check_call([compilers[index], "standalone", "--loops", source, "-o", native])
                elapsed = (perf_counter() - start) * 1000
                assert native.read_bytes() == expected, compilers[index]
                if trial:
                    samples[index].append(elapsed)
        print(f"Identical refinement code, build {median(samples[0]):.3f} and {median(samples[1]):.3f} ms")
    installed = folder / "ordinary"
    check_call([s3, "stages", "--refine-loops", "-o", installed])
    assert (installed / "walk-refine").read_bytes() == native.read_bytes()
    if directory := os.getenv("SLANG_LAYOUTS"):
        assert (Path(directory) / "walk-refine").read_bytes() == native.read_bytes()
    compare([(0, 0)], [[0]])
    compare([(-2147483648, 2147483647), (0, 0), (0, 0)], [[2], [0], [1]])
    compare([(0, 0), (0, 0), (-1, 1)], [[1, 2], [2, 0], [2, 2]])
    for width in (1, 2, 31, 256):
        compare([(7, int(i % 8 == 7)) for i in range(16)],
                [[min(i + 1, i | 7)] * width for i in range(16)])
    for width in (1, 2, 5, 8):
        compare([(rng.choice([-32, 32]), rng.randrange(3)) for _ in range(32)],
                [[rng.randrange(32) for _ in range(width)] for _ in range(32)])
    # Repeated columns flank a distinct column. Changing only the last
    # target must prevent compaction, even when first-round labels agree.
    for split in [False, True]:
        weights = [(0, int(i == 0)) for i in range(24)]
        rows = []
        for i in range(len(weights)):
            destination = max(0, i - 1)
            tail = 1 if split and i == 23 else destination
            rows.append([destination, destination, 0, 0, destination, tail])
        compare(weights, rows)
    # Equal endpoints select the same candidate. A single interior
    # difference becomes visible only after that target splits.
    weights = [(0, int(i == 0)) for i in range(24)]
    for where in [1, 9, 22]:
        rows = [[max(0, i - 1), i, max(0, i - 1), i] for i in range(24)]
        rows[where][2] = 23
        compare(weights, rows)

    # The last cell can invalidate an otherwise stable wide partition.
    # Every other row has the same successor classes as its representative.
    for width in [63, 64, 65, 256]:
        weights = [(i % 2, 0) for i in range(12)]
        rows = [[(i + j) % len(weights) for j in range(width)] for i in range(len(weights))]
        compare(weights, rows)
        rows[-1][-1] ^= 1
        compare(weights, rows)
    # A third distinct row fits in the direct pass. The fourth forces
    # a restart from the original labels. Interleave classes so a
    # partially assigned ID would change the eventual output order.
    for width in [64, 127, 256]:
        weights = [(i % 3, 0) for i in range(18)]
        rows = [[0] * width for _ in weights]
        rows[3][-1] = 1
        rows[6][-1] = 2
        compare(weights, rows)
        rows[9][-2] = 2
        compare(weights, rows)
        for _ in range(3):
            rows = [[rng.randrange(len(weights)) for _ in range(width)] for _ in weights]
            compare(weights, rows)
    print("Signed weights, bucket collisions, ordered edges and recursive classes agree")

    # Force the final raw pass on a small graph so both success and
    # failure of the endpoint proof can be checked against the interpreter.
    forced = folder / "last.s"
    forced.write_text(source.read_text().replace("1048576 budget#", "0 budget#"))
    final_pass = folder / "last"
    check_call([*build, forced, "-o", final_pass])
    for unique in [0, 63, None]:
        rows = [[0] * 64 for _ in range(8)]
        for i, row in enumerate(rows):
            row[1] = i // 4
            if unique is not None:
                row[unique] = (i + 2) % 8
            else:
                # The last row duplicates a previous row in the same class.
                row[0] = row[-1] = 5 if i == 7 else i
        request = lines(["refine", 64, "0 1 " * 4, "0 " * 8,
                         *[" ".join(map(str, row)) for row in rows]])
        expected = list(range(8)) if unique is not None else [0, 1, 2, 3, 4, 5, 6, 5]
        for command in [[s3, "run", forced], [final_pass]]:
            assert list(map(int, check_output(command, input=request).split())) == expected

    # No endpoint is unique. Force the final split, keeping all
    # sampled destinations equal. An interior change must distinguish
    # the third row and force a full restart on the fourth variant.
    for variants in (2, 3, 4, 5):
        rows = [[0] * 64 for _ in range(12)]
        for i, row in enumerate(rows):
            row[62] = (i // 2) % variants
        request = lines(["refine", 64, "0 1 " * 6, "0 " * 12,
                         *[" ".join(map(str, row)) for row in rows]])
        expected = [i % (2 * variants) for i in range(12)]
        for command in [[s3, "run", forced], [final_pass]]:
            assert list(map(int, check_output(command, input=request).split())) == expected

    # Exactly two rounds remain. Swapping two destinations splits both
    # classes, then stabilizes. Unique raw destinations alone cannot
    # force singleton IDs on either pass.
    forced.write_text(source.read_text().replace("1048576 budget#", "1024 budget#"))
    check_call([*build, forced, "-o", final_pass])
    for swap in [False, True]:
        targets = list(range(8))
        if swap:
            targets[0], targets[1] = 1, 0
        request = lines(["refine", 64, "0 1 " * 4, "0 " * 8,
                         *[(str(target) + " ") * 64 for target in targets]])
        expected = [0, 1, 2, 3, 2, 3, 2, 3] if swap else [0, 1] * 4
        for command in [[s3, "run", forced], [final_pass]]:
            assert list(map(int, check_output(command, input=request).split())) == expected

    # The 65th pass uses raw successors. Each twin must become distinct.
    groups = compare([(0, int(i % 1024 == 1023)) for i in range(2048)],
                     [[min(i + 1, i | 1023)] * 8 for i in range(2048)], True)
    assert groups == list(range(2048))
    # At the exact cell limit the prior class still participates.
    assert compare([(0, i % 2) for i in range(2048)],
                   [[0] * 256 for _ in range(2048)], True) == [0, 1] * 1024
    for data in ["wrong\n1\n0\n0\n0", "refine\n0", "refine\n257",
                 "refine\n256\n" + "0 " * 2049, "refine\n1\n1 2\n0",
                 "refine\n1\n1\n0\n-1", "refine\n1\n2147483648\n0\n0",
                 "refine\n2\n0\n0\n0", "refine\n1\n0\n0\n0 1"]:
        for image in (native, stage):
            error = run([image], input=data.encode(), capture_output=True, timeout=2)
            assert (error.returncode, error.stdout) == (2, b"\n invalid fallback graph"), (image, error)

    sample = folder / "sample.s"
    binary = folder / "sample"
    for program in [
        "65 66 67 row l -1 0 row l row 0 first [l] row -2 last [l] first~ last~ >",
        "0 pad l -2147483648 42 2147483647 row l row 0 x [l] row -1 y [l] x~ y~ >",
        "{ i~ 3 == <-? // 1 2 3 row l i; again.. } again$ 0 i# again. row length #l length~ >",
        "1 row l -2 row l -7 row -1 l= row 0 a [l] row -1 b [l] a~ b~ * =~ product# product~ >",
        "3 row l row 0 old [l] row l- row 0 old [l] old~ >",
        "42 row l row 0 old [l] row 8 old [l] old~ 1 + =~ plus# plus~ >",
        "'λ ~name~' >",
        "' 42 > ' emit$ emit.",
        "1 first# 2 second# first~ > second~ >",
        "1 row l 42 row l row -1 x [l] x~ row l row 2 y [l] y~ >",
        "2 row l 9 row 1 l= row 0 x [l] row -2 x [l] x~ >",
        "a <_ a~ > a~ 13 % =~ result# result~ >",
        "{ i~ 5 >>= <-? // i~ > i; step.. } step$ 0 i# step.",
        "{ 5 > } emit$ 3 4 <<= emit.? // 4 4 >> emit.! // 0 0 << emit.? //",
    ]:
        sample.write_text(program)
        check_call([*build, sample, "-o", binary])
        data = lines([-2147483648])
        assert check_output([binary], input=data, timeout=2) == check_output([s3, "run", sample], input=data), program

    # Keep one list length across the back edge only when it is stable.
    # Probe the emitted comparison as well as the observable behavior.
    pinned = bytes.fromhex("85c00f89030000004401c84439c8")
    for setup, body, expected_checks in [
        ("", "row i~ x [l] x~ > i~ row -1 l=", 2),
        ("", "row i~ x [l] x~ other l row -1 y [l] y~ >", 0),
        ("", "row i~ x [l] x~ other l row -1 y [l] y~ > i~ row 0 l=", 3),
        ("", "i~ row -1 l= row -1 x [l] x~ >", 2),
        ("", "row i~ x [l] x~ >", 0),
        ("", "row i~ x [l] x~ > 77 row l 33 row -1 l= row -1 y [l] y~ >", 0),
        ("", "row -1 x [l] x~ row 0 l= x~ > row l-", 0),
        ("", "row i~ x [l] x~ > line <_ {~line~} row /l x~ row -1 l= row -1 y [l] y~ >", 0),
        ("", "line <_ {~line~} row /l row -1 x [l] x~ row 0 l= x~ >", 0),
        ("{ row l- 88 row l } change$", "row -1 x [l] x~ > change. x~ row -1 l= row -1 y [l] y~ >", 0),
        ("{ row l- } change$", "row i~ x [l] x~ row -1 l= x~ > i~ 0 == change.? //", 0),
    ]:
        program = (setup + " { i~ 3 == <-? // " + body + " i; step.. } step$ "
                   "11 row l 22 row l -2 i# step. 33 row l -1 i# 0 1 == step.? // 0 1 == step.! //")
        sample.write_text(program)
        check_call([*build, sample, "-o", binary])
        assert binary.read_bytes().count(pinned) == expected_checks, program
        data = lines(["4 5", "7", "8 9 10"] * 3)
        actual = check_output([binary], input=data, timeout=3)
        assert actual == check_output([s3, "run", sample], input=data, timeout=3), (program, actual)

    # An unrelated protocol exercises a short tag, mismatch recovery,
    # repeated reads, row replacement and an empty final list.
    sample.write_text("""{ {wrong tag} > } mismatch$
tag <_ {~tag~} {ok} = mismatch.! //
line <_ {~line~} values /l values count #l count~ > count~ >
line <_ {~line~} values /l values count #l count~ >""")
    check_call([*build, sample, "-o", binary])
    for tag in ["ok", "okextra", "o", "x", ""]:
        data = lines([tag, "-7 2 10 ", ""])
        assert check_output([binary], input=data) == check_output([s3, "run", sample], input=data)
    # Place a digit, separator, sign or final newline on either side
    # of the 4 KiB refill. The final row can also end at EOF.
    sample.write_text("line <_ {~line~} row /l row count #l count~ > row -1 v [l] v~ >")
    check_call([*build, sample, "-o", binary])
    for prefix in ["", "10 "]:
        for last in ["7 ", "-2147483648", "42", "9", "456 ", "7890 ", "12345 "]:
            for newline in ["", "\n"]:
                data = (prefix + "1 " * 2047 + last + newline).encode()
                assert check_output([binary], input=data) == check_output([s3, "run", sample], input=data)
    # There must be enough lookahead to exercise each buffered width.
    sample.write_text("line <_ {~line~} row /l row 0 first [l] first~ >")
    check_call([*build, sample, "-o", binary])
    for value in [9, 10, 99, 100, 999, 1000, 9999, 10000, 2147483647]:
        data = f"{value} 0 0 0\n".encode()
        assert int(check_output([binary], input=data)) == value
    for data in [b"1 " * 524289, b"3 X ", b"9 2147483648 ", b"9 - ",
                 b"12a 0 0", b"123a 0 0", b"1234a 0 0"]:
        result = run([binary], input=data, capture_output=True, timeout=3)
        assert result.returncode == 2, data[:10]
    sample.write_text("line <_ {~line~} row /l 1 2 3 row l row count #l count~ >")
    check_call([*build, sample, "-o", binary])
    for cells in [524285, 524286]:
        result = run([binary], input=b"0 " * cells + b"\n", capture_output=True, timeout=4)
        assert result.returncode == (0 if cells == 524285 else 2)
        if not result.returncode:
            assert int(result.stdout) == 524288
    for program, status, output in [
        ("0 row l row 1 x [l] x~ >", 2, None),
        ("{ 1 x# } unused$ x~ >", 2, None),
        ("{ 1 > } a$ { a.. } b$ b.", 0, b"\n 1"),
        ("42 > 7 <--", 7, b"\n 42"),
        ("2 <--", 2, b""),
        ("2147483647 1 + =~ x# x~ >", 2, None),
        ("4 0 % =~ x# x~ >", 2, None),
    ]:
        sample.write_text(program)
        check_call([*build, sample, "-o", binary])
        result = run([binary], capture_output=True, timeout=2)
        assert result.returncode == status and (output is None or output == result.stdout), program
    last = binary.read_bytes()
    for program in ["missing~ >", "1 2 row l=", "1 2 3 row l-", "unknown.", "x <_ 1 x#", "1 0 / =~ x#", "1 2 + x#", "args~ >",
                    "1 1 == <-? //", "1 2", "{ loop. } loop$ loop.", "{hi} ~", "line <_ {~line~} row /l line~ >",
                    "x <_ x~ ~", "{ 1 > } a$ { 2 > } a$ a.", "1.5 >",
                    "1 x# x <_ {~x~} row /l", "x <_ {~other~} row /l",
                    "{ line <_ {~line~} row /l } read$ read. line;",
                    "row <_ {~row~} row /l", "1 2 << undefined.? //",
                    "{ later. } early$ { 5 > } later$ early.",
                    "{ 1 2 << again.? // } again$ again.",
                    "{ 1 > } a$ { a.. 2 > } b$ b.", "{ spin.. 1 > } spin$ spin.",
                    "1 2 + =~ x# x~ >_", "x@ l-", "local: l-", "name{value} l-",
                    "1 ::local#", "1 name# {oops} late$", "broken {tag", "x <_ {~x~~x~} a /l",
                    "{ 1 a~~# a~~ > } show$ show.", "{ '~value~' > } show$ show.",
                    "2147483648 >", "-2147483649 >", "1 2 / =~ x# x~ >"]:
        sample.write_text(program)
        result = run([*build, sample, "-o", binary], capture_output=True, timeout=3)
        assert result.returncode != 0 and last == binary.read_bytes(), program
    print("Loop operations, invalid programs, graph bounds and exact fallback passed")
