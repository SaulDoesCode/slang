"""Compare counted integer programs through the installed compiler and both CLI routes."""
import os
import sys
from itertools import product
from pathlib import Path
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
cli = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
compiler = Path(os.environ.get("SLANGC", root / "target/dev/slangc")).resolve()
isolated = {"PATH": ""}


def compile_source(source, reject=False):
    result = run([compiler], input=source.encode(), cwd=root / "core",
                 capture_output=True, env=isolated, timeout=10)
    if reject:
        assert result.returncode == 2 and result.stderr and not result.stdout, (source, result.stderr)
        return
    assert result.returncode == 0 and result.stdout.startswith(b"\x7fELF"), (source, result.stderr)
    app.write_bytes(result.stdout)
    app.chmod(0o700)


def check_staged():
    assert b"INTERP" not in check_output(["readelf", "-l", app])
    check_call([cli, "standalone", "--stages", compiler.parent, "--loops",
                program, "-o", staged], cwd=root / "core", timeout=10)
    assert staged.read_bytes() == app.read_bytes()


def compare(source, counts=(0,), hosted=False, data=b""):
    program.write_text(source)
    compile_source(source)
    if hosted:
        check_staged()
        check_call([cli, "standalone", program, "-o", older], cwd=root, timeout=15)
    check_output_lines(counts, hosted, data)


def check_output_lines(counts, hosted, data):
    for count in counts:
        args = ["item"] * count
        expected = check_output([cli, "run", program, *args], input=data, cwd=work, timeout=10)
        for exe in ([app, older] if hosted else [app]):
            actual = check_output([exe, *args], input=data, cwd=work, env=isolated, timeout=10)
            assert actual == expected, (program.read_text(), count, exe, expected, actual)


with TemporaryDirectory() as temp:
    work = Path(temp)
    program, app, staged, older = (work / name for name in ("test.s", "app", "staged", "older"))
    counts = (0, 1, 2, 3, 4, 7, 19, 100)
    for name in ("sum", "score", "pair", "snapshot", "loop",
                 "choice", "independent", "decisions", "divergent", "fraction", "selector", "float-guard",
                 "lanes", "dyadic", "real", "ordered", "balance"):
        compare((root / f"examples/standalone-{name}.s").read_text(), counts, hosted=True)

    # Constant appends straddle the inline and block-copy paths.
    # Include a nonempty destination, signed limits and a second list.
    for width in (5, 6, 7, 32, 129):
        values = [-2147483648, 2147483647] + [i - 64 for i in range(width - 2)]
        batch = " ".join(map(str, values))
        compare(f"8 other l 9 xs l {batch} xs l other 0 first [l] first~ > "
                "xs joined l/ {~joined~} >")
    compile_source("{1 xs l} fill$ 524283 fill &&& 1 2 3 4 5 6 xs l 9 >")
    full = run([app], cwd=work, env=isolated, capture_output=True, timeout=5)
    assert full.returncode == 2 and b"capacity" in full.stderr and not full.stdout

    # Every fractional residue at a denominator of 256, including
    # leading fractional zeros and the full signed integer range.
    edges = (-2147483648, -2147483647, -257, -1, 0, 1, 257, 2147483647)
    compare(" ".join(f"{n} {1 << bits} / =~ >" for bits in range(9) for n in edges))
    compare(" ".join(f"{n} 256 / =~ >" for n in range(-128, 128)))
    compare("amount <_ amount~ 8 / =~ > amount~ 5 + =~ 2 / =~ >", data=b"-3\n")
    # Rounded scalar arithmetic never reassociates adjacent steps.
    compare("5 3 / =~ > 5 512 / =~ > 1 4 / =~ 0.1 + =~ >")
    compare("1 3 / =~ saved# saved~ > saved~ 1.2 * =~ -0.1 - =~ >")
    compare("-1 3 / =~ a# 4 7 / =~ b# a~ b~ - =~ c# c~ > a~ b~ + =~ >")
    compare("{ ⟨s⟩private argc~ 3 / =~ 0.1 + =~ s# s~ 1.2 * =~ > } show$ show. show.", counts)
    compare("a <_ a~ 3 / =~ > b <_ b~ 7 / =~ > 12 >", data=b"-23\n45\n")
    compare(" ".join(f"{x} 3 / =~ -0.125 + =~ 0.333333 * =~ >" for x in edges))
    compare("0 3 / =~ -1 * =~ > 1 3 / =~ 3 * =~ 1 - =~ >")
    for op in ("==", "<<", "<<=", ">>", ">>="):
        compare("{1 >} yes$ {0 >} no$ argc~ 3 / =~ 0.1 + =~ v# "
                f"v~ 1.1 {op} yes.? no.! //", counts)
    for bad in ("1 0 / =~ >", "1 -2 / =~ >", "1 2 / >", "1 3 / =~ 0 / =~ >",
                "1 3 / =~ z# 4 z# z~ >", "4 z@ 1 3 / =~ z# z~ >",
                "1 3 / =~ a# a~ unknown~ + =~ >", "2 3 / =~ 0.1 + >",
                "2 3 / =~ 0.1 % =~ >", "1 3 / =~ 0.1234567 + =~ >"):
        compile_source(bad, reject=True)
    # Ordered binary64 columns keep the rounded result of every operation.
    # A reassociated sum or a reduction of integer dividends differs here.
    column = "std/line.s. 1 2 -3 xs l ⟪xs…⟫ 3 / =~ ⨝ ys into "
    compare(column + "ys joined l/ {~joined~} >")
    compare(column + "ys -1 item [l] item~ > ys -4 item [l] item~ >")
    compare(column + "ys ys lcopy ys lsum > n~ > ys l- ys lsum > n~ >")
    compare(column + "ys copy lcopy 4 7 / =~ copy -1 l= 2 3 / =~ copy 3 l= "
            "copy lsum > ys lsum > copy line l/ {~line~} >")
    compare(column + "4 7 / =~ tmp# ys 3 tmp [l] tmp~ > ys 0 tmp [l] "
            "9 7 / =~ tmp# tmp~ > tmp~ ys 1 l= ys lsum >")
    compare(column + "4 7 / =~ ys l ys len #l len~ > ys lsum >")
    compare(column + "ys l- ys joined l/ {~joined~} >")
    compare("std/line.s. 2147483647 1 -2147483647 xs l "
            "⟪xs…⟫ 3 / =~ ⨝ ys into ys lsum >")
    compare("std/line.s. -2 2 7 xs l ⟪xs…⟫ 8 / =~ 0.125 + =~ ⨝ ys into "
            "ys 0 result [l] result~ > ys lsum >")
    for invalid in ("ys 0 item [l] item <_ item~ >", "7 ys l", "ys byte_stdout", "ys lprod >", "{x} ys l",
                    "ys 0 item [l] 3 item# item~ >", "ys zz lcopy 3 zz 0 l="):
        compile_source(column + invalid, reject=True)
    compare("std/line.s. 1 3 / =~ col l 7 8 / =~ col l -9 4 / =~ 0.125 + =~ saved# "
            "saved~ col 0 l= col lsum > col joined l/ {~joined~} >")
    compare("std/line.s. 1 2 3 xs l ⟪xs…⟫ 4 / =~ ⨝ first into first lsum > "
            "⟪xs…⟫ 2 / =~ ⨝ second into second joined l/ {~joined~} >")
    compare("2147483647 1 / =~ 0.125 + =~ col l -2147483648 2 / =~ col l "
            "col joined l/ {~joined~} >")
    # Pairs start after the checked first iteration. Check all cells,
    # including signed limits, either tail and a nonzero source bank.
    packed_divide = bytes.fromhex("66 0f 5e c3")
    pipeline = "3 / =~ 0.1 + =~ -1.25 * =~ 0.75 - =~ 7 / =~"
    values = [-2147483648, -9, 0, 7, 2147483647, 5, -33, 1, -2]
    for length in (1, 2, 3, 4, 8, 9):
        cells = " ".join(map(str, values[:length]))
        compare("7 pad l pad size #l " + cells + " xs l ⟪xs…⟫ " + pipeline +
                " ⨝ column into column joined l/ {~joined~} >")
        assert packed_divide in app.read_bytes()
    # A fifth literal, a live binding and checked integer work
    # must each stay on the scalar route.
    for prefix, steps in (("", pipeline + " 0.5 * =~"),
                          ("2 3 / =~ bias# ", "3 / =~ bias~ + =~"),
                          ("", "4 - =~ 3 / =~")):
        compare(prefix + "1 2 3 4 5 xs l ⟪xs…⟫ " + steps +
                " ⨝ column into column joined l/ {~joined~} >")
        assert packed_divide not in app.read_bytes()
    compile_source("std/line.s. {1 xs l} fill$ 524288 fill &&& "
                   "⟪xs…⟫ 3 / =~ ⨝ ys into ys len #l len~ > ys -1 last [l] last~ >")
    assert check_output([app], cwd=work, env=isolated, timeout=5) == b"\n 524288\n 0.3333333333333333"
    print("Ordered sums, column snapshots, real memory precedence and bounds passed")
    # A scaled slot keeps its original checked dividend. Exercise
    # independent scales and a later numeric operation in each arm.
    compare("1 8 / =~ saved# saved~ > 1 4 / =~ 2 + =~ >")
    compare("5 8 / =~ 0.25 + =~ a# -3 4 / =~ 0.125 + =~ b# "
            "a~ > b~ > a~ 0.5 * =~ 0.125 + =~ > b~ -0.25 - =~ >")
    compare("amount <_ amount~ 1 - =~ 8 / =~ 0.25 + =~ result# "
            "result~ 0.5 * =~ second# second~ > result~ >", data=b"-9\n")
    compare("42 score# { ⟨score⟩private argc~ 4 / =~ 0.125 + =~ score# score~ > } show$ "
            "show. show. score~ >", (0, 1, 5))
    compare("{ 3 2 / =~ :portion# :portion~ > } show$ show. show.")
    for bias in ("0.125", "-0.125", "0.03125"):
        compare(" ".join(f"{x} 1 / =~ {bias} + =~ >" for x in edges))
        for dest in ("xs", "mapped"):
            compare(" ".join(map(str, edges)) + " xs l ⟪xs…⟫ 4 / =~ " +
                    f"{bias} + =~ ⨝ {dest} into {dest} joined l/ {{~joined~}} >")
    compare("{1 >} hi$ {0 >} lo$ argc~ 8 / =~ 0.25 + =~ a# "
            "a~ 0.5 >>= hi.? lo.! //", counts)
    for threshold in ("-16384.125", "-0.375", "0.125", "0.375", "16384.125", "-0.3"):
        compare("{1 >} hi$ {0 >} lo$ " + " ".join(
            f"{n} 4 / =~ 0.125 + =~ {threshold} {op} hi.? lo.! //"
            for n in (-65537, -65536, -2, -1, 0, 1, 65535, 65536, 65537)
            for op in ("==", "<<", ">>=")))
    for bad in ("2 8 / =~ a# 1 a# a~ >", "1 a# 2 8 / =~ a# a~ >",
                "1 a@ 2 8 / =~ a# a~ >", "2 8 / =~ a# 4 2 / =~ a# a~ >",
                "2 8 / =~ a# a~ 0.1 + =~ >", "2 8 / =~ a# a~ 1.5 * =~ >",
                "1 xs l ⟪xs…⟫ 2 / =~ ⨝ ys into xs j l/ {~j~} >",
                "1 xs l ⟪xs…⟫ 2 / =~ ⨝ ys into ys j l/ {~j~} > 1 >"):
        compile_source(bad, reject=True)
    print("Exact decimal lanes, scaled slots, wide intermediates and checked consumers passed")
    # Exercise both sides of each integer cut and every comparison.
    # Exact tenths, nonintegral negative cuts and the precision limit
    # distinguish floor from truncation and rounding before division.
    for divisor, threshold, floor in (
        (3, "2.1", 6), (3, "-2.1", -7), (3, "2", 6),
        (10, "-0.1", -1), (10, "0.3", 3), (1, "0.000001", 0),
        (1000, "999999.999999", 999999999), (1000, "-999999.999999", -1000000000),
        (999, "999999.001001", 998999001), (999, "-999999.001001", -998999002),
    ):
        compare("{1 >} hit$ {0 >} miss$ " + " ".join(
            f"{x} {divisor} / =~ {threshold} {relation} hit.? miss.! //"
            for x in (-2147483648, floor - 1, floor, floor + 1, 2147483647)
            for relation in ("<<", "<<=", "==", ">>", ">>=")))
    compare("{1 >} hit$ {0 >} miss$ amount <_ amount~ 2 + =~ 3 / =~ -2.1 >>= hit.? miss.! //", data=b"-9\n")
    for expression in ("0 / =~ 0.1", "-3 / =~ 0.1", "1001 / =~ 0.1", "3 / =~ 0.0000001",
                       "3 / =~ 1000000", "3 / =~ 1.", "3 / =~ 2..1", "3 / =~ bad~",
                       "3 / =~ 2.1x", "3 / =~ 2.1 3 +", "3 / =~ -", "3 / =~ 1e2"):
        compile_source(f"{{1 >}} hit$ {{0 >}} miss$ 6 {expression} >>= hit.? miss.! //", reject=True)
    # Guarded replacement runs at the call site. A later binding
    # can change the same named formula without touching its body.
    select = ("{+} op` {{*} op`} scale$ {{3 ~op~ =~} ~} step$ {step..} inner$ "
              "argc~ 2 >>= scale.? // 4 inner.. > {-} op` 8 inner.. >")
    compare(select, (0, 1, 2, 3))
    compare(select.replace("scale.?", "scale.!"), (0, 2))
    compile_source(select.replace("{step..}", "{step.}"), reject=True)
    compile_source(select.replace("inner..", "inner."), reject=True)
    compare(select.replace("4 inner..", "argc~ 4 + =~ inner.."), (0, 3))
    chain = ("{+} op` {{*} op`} scale$ {{-} op`} lower$ {{3 ~op~ =~} ~} step$ "
             "{step.. {2 ~op~ =~} ~} both$ argc~ 2 >>= scale.? // "
             "argc~ 4 >>= lower.? // 8 both.. >")
    compare(chain, counts)
    compare(chain.replace("8 both..", "{both.. {3 ~op~ =~} ~} third$ 8 third.."), counts)
    compare("{+} op` {{x~ 2 ~op~ =~} ~} apply$ 4 x# apply. > 9 x# apply. >")
    compare("{+} op` {{x~ 2 ~op~ =~} ~} apply$ 4 x@ 9 x# apply. >")
    composed = (root / "examples/standalone-selector.s").read_text()
    compare(composed.replace("4 / =~ >", ">"), counts)
    divergent = (root / "examples/standalone-divergent.s").read_text()
    compare(divergent.replace("⟪xs", "{{second.} pick`} reset$ ⟪xs")
            .replace("choose.? //", "choose.? // x~ 7 >>= reset.? //"), counts)
    # No selected arithmetic can execute speculatively. Both the
    # unselected overflow and zero divisor must stay unreachable.
    safe = ("{+} op` {{%} op`} swap$ {{0 ~op~ =~} ~} step$ "
            "argc~ 1 == swap.? // 12 step.. >")
    compare(safe, (0, 2))
    huge = safe.replace("{%}", "{*}").replace("0 ~op~", "2 ~op~").replace("12 step.", "1073741824 step.")
    compare(huge)
    fork = ("std/line.s. 5 1 4 0 6 2 xs l {{*} op`} scale$ {{x~ 2 ~op~ =~} ~} step$ "
            "⟪xs…⟫ x# {+} op` x~ 3 >>= scale.? // step. ⨝ ys into ys lsum >")
    compare(fork)
    # A lane shadows numbers but still observes installed memory.
    for setup in ("4 x@ ", "4 x# ", "4 x@ 9 x# ", "4 x# 9 x@ ",
                  "9 x# 7 prev l prev 8 x [l] ", "9 x# 7 prev l prev 0 x [l] "):
        compare(fork.replace("5 1 4", setup + "5 1 4"))
    # The first guard sees the original x. A later capture of the same
    # spelling changes the operand without changing that decision.
    rewrite = fork.replace("⟪xs", "{{x~ 10 ~incby~ =~} ~} bump$ ⟪xs")
    compare(rewrite.replace("step. ⨝", "{+} incby` bump. x# step. ⨝"))
    for relation in ("<<", "<<=", "==", ">>", ">>="):
        compare(fork.replace(">>=", relation))
    # The same relation can select a different operation for each item.
    # Both saved and direct decisions must use the signed boundary.
    ratio = fork.replace("5 1 4 0 6 2", "-8 -7 -6 0 6 7 8")
    for relation in ("<<", "<<=", "==", ">>", ">>="):
        compare(ratio.replace("3 >>=", f"3 / =~ -2.1 {relation}"))
    compare(ratio.replace("3 >>=", "10 / =~ 0.6 ==").replace("scale.?", "scale.!"))
    compare(rewrite.replace("step. ⨝", "{+} incby` bump. x# step. ⨝")
            .replace("3 >>=", "2 / =~ 1.5 >>="))
    for bad in ("0 / =~ 1.5", "2 / 1.5", "2 / =~ 1.5x", "x~ / =~ 1.5"):
        compile_source(fork.replace("3 >>=", bad + " >>="), reject=True)
    compare(fork.replace("5 1 4", "3 threshold# 5 1 4").replace("3 >>=", "threshold~ >>="))
    compare(fork.replace("scale.?", "scale.!"))
    compare(fork.replace("ys into ys", "xs into xs"))
    for malformed in (fork.replace("3 >>=", "3 +"), fork.replace("3 >>=", "absent~ >>="),
                      select.replace("{+} op` ", ""), select.replace("{+}", "{future.}"),
                      select.replace("{+}", "{~text~}"), select.replace("3 ~op~", "3 ~other~"),
                      select.replace("{*}", "{1 >}"), select.replace("3 ~op~", "3 ~op~ 9"),
                      "42 op@ " + select, select + " 42 op@",
                      fork.replace("x# {+} op`", "x#"), fork.replace("op`", "x`").replace("~op~", "~x~"), fork.replace("x~ 2", "absent~ 2"),
                      fork.replace("step. ⨝", "missing. ⨝"), fork.replace("step. ⨝", "⨝")):
        compile_source(malformed, reject=True)
    for checked in (safe, huge):
        compile_source(checked)
        error = run([app, "x"], cwd=work, env=isolated, capture_output=True, timeout=5)
        assert error.returncode == 2 and not error.stdout and b"integer overflow" in error.stderr
    print("Finite operators, script choices, nested calls and isolated lane bindings passed")

    # The standalone graph examples share the ordinary list and input
    # operations. Check the full output, including spelling and misses.
    cases = {
        "columns": [b"0 2 1 2\n7 5 3 9\n8 9 0\n", b"0 2 1\n7\n8 9 0\n",
                    b"-1 0 1\n+32 003 -4\n100 42 2\n", b"\n\n\n",
                    b"-2147483648 2147483647\nx y\nkeep\n",
                    ("0\u20091 -1\nabc 000 +7\n" + "x" * 4097 + " y z").encode()],
        "successors": [b"1 0 -1 3\n2 003\n+32 10\n4 -00\n5\n", b"\n"],
    }
    for name in ("graph", "width", "heads", "chains", "links"):
        cases[name] = []
        for width in ((3,) if name == "graph" else (1, 3, 7)):
            for size in (0, 1, 4, 11):
                table = [[str((i + j * j) % max(1, size // 2)) for j in range(width)]
                         for i in range(size)]
                lines = [] if name == "graph" else [str(width)]
                if name in ("graph", "width"):
                    lines.append(" ".join(str(size - 1 - i) for i in range(size)))
                lines.append(" ".join(str(i % width) for i in range(size)))
                lines.extend("\u2009".join(row) for row in table)
                cases[name].append(("\n".join(lines) + "\n").encode())
    # Reach older siblings, fail a complete search and distinguish
    # exact spellings even when keys have the same numeric value.
    cases.update(probe=[], groups=[], signatures=[], partition=[])
    for size in (0, 1, 2, 7, 33):
        ids = " ".join(map(str, range(size)))
        columns = " ".join("0" for _ in range(size))
        rows = [f"0 {i % 5} {i % 3} 0" for i in range(size)]
        keys = ["1", "01", "+1", "β", "ββ", "σ"] * 6
        requests = " ".join(["missing", *keys][:size])
        numeric = " ".join(str(i % 3 - 1) for i in range(size))
        for name, header in (("probe", [numeric]),
                             ("groups", [" ".join(keys[:size]), requests]),
                             ("signatures", [ids])):
            lines = ["4", *header, columns, *rows]
            cases[name].append(("\n".join(lines) + "\n").encode())
        cases["partition"].append(("\n".join(["4", ids, *rows]) + "\n").encode())
    cases["partition"].extend([
        b"2\n0 1 2 3\n-2147483648 7\n2147483647 -9\n-2147483648 7\n0 7\n",
        b"3\n0 1 2 3\n1 0 1\n01 0 1\n1 0 1\n1 0 01\n",
    ])
    for name, inputs in cases.items():
        program.write_bytes((root / f"examples/standalone-{name}.s").read_bytes())
        compile_source(program.read_text())
        check_staged()
        for data in inputs:
            check_output_lines((0,), False, data)
        if name == "columns":
            for bad in (b"+", b"2x", b"-2147483649", b"2147483648"):
                result = run([app], input=bad + b"\n9\n1\n", env=isolated,
                             capture_output=True, timeout=5)
                assert result.returncode == 2 and result.stderr == b"invalid list index\n" and not result.stdout, result
        if name in ("graph", "width", "heads", "chains", "links"):
            header = b"" if name == "graph" else b"3\n"
            if name in ("graph", "width"):
                header += b"0 1\n"
            data = header + b"0 1\n1 0 1\n0 1\n"
            for command in ([cli, "run", program], [app]):
                result = run(command, input=data, capture_output=True, timeout=5)
                assert (result.returncode, result.stdout) == (2, b"\n invalid fallback graph"), result
    for left, right in (("", ""), ("", "abc"), ("abc", "abcd"),
                        ("βγ", "βδ"), ("001", "1"), ("a" * 128, "a" * 128)):
        compare("{" + left + "} x@ {" + right + "} y@ {1 >} hit$ {2 >} miss$ "
                "{~x~} {~y~} = hit.? miss.! //")
    for pair in ("{~x~} 7", "7 {~x~}"):
        compare("{001} x@ " + pair + " + =~ >")
        compile_source("{001} x@ " + pair + " >", reject=True)
    compare("{2147483647} x@ {~x~} 257 * =~ -2147483648 - =~ 17 % =~ >")
    compare("3 item@ 1 2 == 7 item@! // {~item~} >")
    compare("1 2 == later~ item@? // 1 later# 5 >")
    compare("2 next# 7 found@ {argc~ 0 == next~ found@? next;? //} assign$ "
            "assign. {~found~} > next~ >", (0, 1))
    compare("9 item# 17 from@ argc~ 0 == {~from~} item@? // 8 item# item~ >", (0, 1))
    # A conditional source read or write cannot initialize its slot on
    # the skipped path. Named intermediate stores still check overflow.
    for bad in ("1 2 == 7 item@? // {~item~} >",
                "1 2 == later~ item@? // later~ > 1 later#",
                "{2147483647} x@ {~x~} 257 * =~ product# product~ 7 % =~ >",
                "{2147483647} x@ {~x~} 65536 * =~ 7 % =~ >",
                "{1} x@ {~x~} 257 * =~ 0 % =~ >"):
        compile_source(bad)
        failed = run([app], env=isolated, capture_output=True, timeout=5)
        assert failed.returncode == 2 and failed.stderr and not failed.stdout, (bad, failed)
    compile_source("1 1 == missing~ item@? // 7 >", reject=True)
    compare("7 8 pos l 22 11 cells l {-1} index@ cells {~index~} pos [l] "
            "{~pos~} > pos 0 value [l] value~ >")
    compare("{} blank@ {~blank~} > -2147483648 fallback@ {z} row l "
            "row 2 fallback [l] {~fallback~} >")
    print("Graph projection, signed indices, complete head and sibling tables and width failures passed")

    inherit = (root / "examples/standalone-inherit.s").read_text()
    compare(inherit, (0, 1, 3), hosted=True)
    for name, shape in (("transfer", (3, 4, 4)), ("row-loops", (4, 4))):
        source = (root / f"examples/standalone-{name}.s").read_text()
        compare(source, hosted=True, data=b"x y\nx y z\nx y\n")
        for sizes in product(*(range(n) for n in shape)):
            data = "".join("x " * n + "\n" for n in sizes).encode()
            check_output_lines((0,), True, data)
        if name == "transfer":
            # No fourth parent exists. A miss without a prior binding
            # must fail before emitting a partial row in strict mode.
            miss = run([app], input=b"x y z\n\nx y\n", capture_output=True, env=isolated, timeout=5)
            assert miss.returncode == 2 and miss.stderr == b"uninitialized binding\n" and not miss.stdout
    # Split and rejoin without losing spelling, and read a saved join
    # after replacing the original. An absent index keeps its old value.
    compare("{0000  0100} {FFFF 0380} x l x y lcopy {Z} y -1 l= "
            "y 1 yy [l] {~yy~} > x 1 xx [l] {~xx~} > x 0 xx [l] {~xx~} >")
    compare("{A} {B} x l {KEEP} prev@ x 10 prev [l] {~prev~} > "
            "x -2 prev [l] x -3 prev [l] {~prev~} >")
    compare("{0000} {FFFF} words l words p l/ {X} words 0 l= "
            "{~p~} row /l row z l/ {~z~} > words v l/ {~v~} >")
    compare("line <_ {~line~} row /l row joined l/ {~joined~} >", data=b"  0000  FFFF  0380\n")
    compare("line <_ {~line~} row /l row joined l/ {~joined~} > 2 >", data=b"03  04\n")
    compare("{abc} row /l row p l/ {~p~} >")
    compare("{0000} {FFFF} x l x x lcopy x j l/ {~j~} >")
    compare("{A} row l row l- row p l/ {~p~} > 9 >")
    for value in ("   ", "0000  0380", "x\ty\r z", "π\u2009ζ\u3000☀", "a\u0085b\u00a0c",
                  "🕊\u1680β\u205fΩ", "α\u2028€\u2029α\u202fα", "a" * 128):
        compare(f"{{{value}}} original@ {{~original~}} row /l row joined l/ {{~joined~}} >")
    compare("a <_ b <_ {~a~} aa /l {~b~} bb /l aa z l/ {~z~} > bb p l/ {~p~} >",
            data=b"x" * 4095 + "π\u2009ζ\n  0000  01".encode())
    for bad in ("{text} x l 7 x l", "7 x l {text} x l", "{A} x l 0 x 0 l=",
                "{x} a@ a~ 1 + =~ >", "{x} a@ 2 a# a~ >", "{A} x l x 0 val [l] val~ 1 + =~ >",
                "{A} x l x byte_stdout", "{A} x l x y lcopy 4 y l", "{~missing~} row /l"):
        compile_source(bad, reject=True)
    for width in range(1, 11):
        # Check both sides of the native short copy, including adjacent
        # multi-byte text and a subsequent edit to the re-split copy.
        cells = "0" * width + " " + "A" * (11 - width) + " Ω"
        compare(f"{{{cells}}} src@ {{~src~}} x /l x first l/ "
                "{~first~} y /l {change} y 0 l= {~first~} > y second l/ {~second~} >")
    # Constants are allocated once. Recopying the literal on every
    # call would consume the entire text arena before the final read.
    word = "a" * 128
    compile_source("{{" + word + "} text@ } fill$ 524288 fill. {~text~} >")
    assert check_output([app], cwd=work, env=isolated, timeout=5) == b"\n " + word.encode()
    compile_source("{" + word + "} xs l { xs text l/ } fill$ 524288 fill. {~text~} >")
    assert check_output([app], cwd=work, env=isolated, timeout=5) == b"\n " + word.encode()
    # Rewrite over 160 MiB while retaining a snapshot, an old join,
    # two references to the same word and a missed read. No live list grows.
    compile_source("{abc} {def} src l src a l/ {~a~} retained l "
                   "{~a~} parts /l parts saved lcopy parts 1 old [l] {~old~} retained l "
                   "{{" + word + "} xs l xs tmp l/ {~tmp~} parts /l xs l- } rewrite$ "
                   "700000 rewrite. saved 0 key [l] saved 9 old [l] "
                   "{~key~} > {~old~} > {~a~} > retained joined l/ {~joined~} >")
    assert check_output([app], cwd=work, env=isolated, timeout=8) == b"\n abc\n def\n abc def\n abc def def"
    rows = (root / "examples/standalone-row-loops.s").read_text()
    loop = "count~ inherit &&&"
    assert rows.count(loop) == 1
    compile_source(rows.replace(loop, "{ " + loop + " } update$ 1200000 update."))
    assert check_output([app], input=b"a b c\nx y z\n", cwd=work,
                        env=isolated, timeout=8) == b"\n 0700 0880 0200"
    # Distinct joined strings kept by the list remain live. Reclamation
    # cannot make a larger live set fit, and failure publishes no stdout.
    compile_source("9 > {" + word + "} xs l {xs tmp l/ {~tmp~} history l} keep$ 510000 keep.")
    full = run([app], cwd=work, capture_output=True, env=isolated, timeout=8)
    assert full.returncode == 2 and not full.stdout and b"capacity" in full.stderr, full
    print("Lossless text cells, immutable joins, Unicode splits and counted row updates passed")

    fill = (root / "examples/standalone-fill.s").read_text()
    compare(fill, hosted=True, data=b"one two\n")
    for row in ("", "one", "19 -10 7", "a b c d e", "π\u2009ζ", "\tfoo  bar\r\n",
                "🕊\u3000β\u00a0☀", "x" * 4095 + "\u205fword"):
        compare(fill, data=row.encode())
    compare("line <_ {~line~} vec /l vec count #l count~ > vec 0 val [l] val~ >", data=b"18 20\n")
    compare("1 2 3 xs l 88 ys l xs ys lcopy xs l- ys line l/ {~line~} >")
    compare("1 2 3 xs l xs xs lcopy xs line l/ {~line~} >")
    compare("xs line l/ {~line~} >")
    compare("{n~ >} inner$ {n~ > 2 inner &&& n~ >} outer$ argc~ outer &&& n~ >", (0, 1, 3))
    compare("{n~ >} emit$ argc~ 2 + =~ emit &&& n~ >", (0, 2))
    compare("{5 >} yes$ {6 >} no$ 1 1 == yes.? no.! //")
    compare("{1 >} hit$ {1 2 == hit.? // 3 >} first$ {4 >} other$ argc~ 1 == first.? other.! //", (0, 1))
    compare("std/line.s. {n~ xs l} fill$ argc~ fill &&& xs lsum > n~ >", (0, 4))
    compare("std/line.s. {n~ xs l} fill$ argc~ fill &&& 42 ys l "
            "⟪xs…⟫ 2 * =~ 1 + =~ ⨝ ys into ys lsum 3 * =~ 7 - =~ score# "
            "{score~ 2 * =~ >} high$ {score~ 1 - =~ >} low$ score~ 12 >>= high.? low.! //", counts)
    compare("std/line.s. 1 2 3 xs l 2 factor# {⟪xs…⟫ factor~ * =~ ⨝ xs into} scale$ "
            "scale. 3 factor# scale. xs lsum >")
    compare("std/line.s. 1 2 3 xs l ⟪xs…⟫ ⨝ ys into ys lsum >")
    compare("std/line.s. 1 2 3 xs l 9 k# 4 k@ 2 k# ⟪xs…⟫ k~ + =~ ⨝ ys into ys lsum >")

    for bad in ("xs line l/ {~wrong~} >", "xs line l/ {~line~} > 9 >",
                "argc~ missing &&&", "{n~ >} emit$ emit &&&", "argc~ 2 &&&",
                "{1 >} yes$ argc~ 2 == yes.? unknown.! //", "⟪xs…⟫ 2 * ⨝ ys into",
                "⟪xs…⟫ 2 * =~ ⨝ ys", "⟪xs…⟫ 2 * =~ ⨝ ys gather", "⟪xs…⟫ 2 > =~ ⨝ ys into",
                "⟪xs…⟫ missing~ + =~ ⨝ ys into", "⟪xs…⟫ 2 * =~ ⨝ ys into missing."):
        compile_source(bad, reject=True)
    for failure in ("{n~ >} emit$ -1 emit &&&",
                    "-2147483648 cursor# cursor: cursor~ >",
                    "2147483647 1 + =~ 8 / =~ 0.25 + =~ score# score~ >",
                    "2147483647 1 + =~ 2 / =~ >",
                    "{1 >} hit$ {0 >} miss$ 2147483647 1 + =~ 3 / =~ 2.1 == hit.? miss.! //",
                    "2147483647 xs l ⟪xs…⟫ 1 + =~ 1 - =~ ⨝ ys into 1 >",
                    "0 xs l ⟪xs…⟫ 0 % =~ ⨝ ys into 1 >"):
        compile_source(failure)
        result = run([app], cwd=work, env=isolated, timeout=5, capture_output=True)
        assert result.returncode == 2 and result.stderr and not result.stdout, (failure, result)
    if "--inventory" in sys.argv:
        print("example                 slangc  hosted")
        for example in sorted((root / "examples").glob("standalone-*.s")):
            direct = run([compiler], cwd=root / "core", env=isolated, input=example.read_bytes(),
                         timeout=10, capture_output=True)
            legacy = run([cli, "standalone", example, "-o", older], cwd=root,
                         timeout=30, capture_output=True)
            assert direct.returncode in (0, 2) and legacy.returncode in (0, 2)
            assert direct.stdout.startswith(b"\x7fELF") == (direct.returncode == 0)
            print(f"{example.stem[11:]:23} {direct.returncode:6} {legacy.returncode:7}")
    print("Counted programs, nested ordinals, integer forks, snapshots and live guards passed")
