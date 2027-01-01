"""Rebuild slangc twice without a host compiler or installed stages."""
import operator
import os
from pathlib import Path
from math import lcm
from statistics import median
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory
from time import perf_counter

root = Path(__file__).resolve().parents[1]
cli = Path(os.environ.get("S3", root / "target/release/s3")).resolve()


def execute(program, data, status=0):
    p = run([program], input=data, env={"PATH": ""}, cwd=work,
            capture_output=True, timeout=10)
    assert p.returncode == status, (program, p.returncode, p.stderr[:150])
    if status:
        assert p.stderr and not p.stdout, (p.stdout[:80], p.stderr[:80])
    else:
        assert not p.stderr, p.stderr[:80]
    return p.stderr if status else p.stdout


def install(path, image):
    path.write_bytes(image)
    path.chmod(0o700)
    assert b"INTERP" not in check_output(["readelf", "-l", path])


with TemporaryDirectory() as temp:
    work = Path(temp)
    if "SLANGC" in os.environ:
        supplied = Path(os.environ["SLANGC"]).resolve()
        install(work / "slangc", supplied.read_bytes())
        (work / "slangc.s").write_bytes(supplied.with_suffix(".s").read_bytes())
    else:
        # Start with the installed CLI seed, then package the current
        # compiler and both libraries with the Slang source builder.
        check_call([cli, "stages", "--compiler", "-o", work / "seed"])
        check_call(["sh", root / "tools/rebuild.sh", work / "seed/slangc", work])
    compiler = work / "slangc"
    source = (work / "slangc.s").read_bytes()
    seed = compiler.read_bytes()
    for i in range(2):
        image = execute(compiler, source)
        assert image == seed
        compiler = work / f"generation{i+2}"
        install(compiler, image)

    app = work / "app"
    example = work / "example.s"
    refiner = (root / "examples/standalone-refine.s").read_bytes()
    for raw, data in [(b"", b""), ("{α 🗺} >".encode(), b""),
                      (b" " * 4095 + b"value <_ value~ 3 + =~ answer# answer~ >", b"-7\n"),
                      (refiner, None)]:
        example.write_bytes(raw)
        check_call([cli, "standalone", "--loops", example, "-o", app])
        assert execute(compiler, raw) == app.read_bytes()
        if data is not None:
            assert execute(app, data) == check_output([cli, "run", example], input=data)

    def compare_program(raw, data=b""):
        example.write_bytes(raw)
        expected = check_output([cli, "run", example], input=data, cwd=work, timeout=5)
        install(app, execute(compiler, raw))
        assert execute(app, data) == expected, raw

    # The walk examples use the program's actual input and cursor
    # destinations. An empty suffix leaves both positions unchanged.
    counted = (root / "examples/byte-count.s").read_text()
    walked = (root / "examples/byte-walk.s").read_text()

    def compare_walk(body, inputs):
        example.write_text(body)
        install(app, execute(compiler, body.encode()))
        for data in inputs:
            expected = run([cli, "run", example], input=data, cwd=work, capture_output=True, timeout=5)
            actual = run([app], input=data, env={"PATH": ""}, cwd=work, capture_output=True, timeout=5)
            assert expected.returncode in (0, 1, 64, 65) and not expected.stderr, expected.stderr[:140]
            assert (actual.returncode, actual.stdout, actual.stderr) == (
                expected.returncode, expected.stdout, b""), (body, data[:40], actual, expected)

    compare_walk(counted, [b"", b"\n", b"6162616261", b"61626161\r\n",
                           b"61626162616261\n", b"00" * 2047 + b"616261\n",
                           b"61" * 4097 + b"6261", b"6162610", b"ffG1", b"61 62",
                           b"616261ffzz\n", b"00" * 4096 + b"0g"])
    compare_walk(walked, [b""])
    for mode in ("stream", "score", "rating", "resume"):
        walk_body = (root / f"examples/byte-{mode}.s").read_text()
        compare_walk(walk_body, [b"", b"61", b"6162", b"61626161", b"6162616261",
                                 b"ABff6162616261\n", b"6162610", b"616261gg",
                                 b"6162" * 1025 + b"61\r\n"])
    resume = (root / "examples/byte-resume.s").read_text()
    for variant in (resume + "\nhistogram~ >", resume.replace("input <_", "input <_ 1 histogram#"),
                    resume.replace("outside.!", "unknown.!"), resume.replace("histogram", "edges")):
        execute(compiler, variant.encode(), 2)
    rating = (root / "examples/byte-rating.s").read_text()
    compare_walk(rating.replace("0 2 0 -3 weights", "7 -1 0 8 weights"), [b"6162616261", b"61"])
    compare_walk(rating.replace("0 2 0 -3 weights", "0 1 weights"), [b"6162616261"])
    # The destination and stop flag must survive both cell widths.
    def boundary_graph(states):
        empty = " {}" * (states - 1)
        return (f"61{empty} labels \\l\n0{' 1' * (states-1)} bases \\l\n"
                f"{states-1} edges \\l\n{'0 ' * states}failure \\l\n"
                f"{'0 ' * (states-1)}1 stops \\l\ninput <_\n" + walked[walked.index("0 pos#"):])
    for states in (128, 129, 256, 257, 1024):
        body = boundary_graph(states)
        compare_walk(body, [b"6161", b"00", b"61", b"", b"6161zz"])
        compare_walk(body.replace("input <_", "61616161 input@"), [b""])
        # A nonterminal destination with bit seven set must continue.
        continued = body.replace("1 stops", "0 stops")
        compare_walk(continued, [b"616161", b"616100"])
    # A word can address state 32767, including the all-ones stopped cell.
    install(app, execute(compiler, boundary_graph(32768).encode()))
    assert execute(app, b"6161").split() == [b"1", b"32767", b"2", b"32767"]
    execute(compiler, boundary_graph(32769).encode(), 2)
    # The first duplicate wins. State one inherits from a later row.
    # An explicit edge to zero masks a matching inherited transition.
    graph = (walked.replace("61 62 61 {}", "{6161ff} {62} {61} {}")
             .replace("0 1 2 3 bases", "0 3 4 5 bases")
             .replace("1 2 3 edges", "1 0 2 3 0 edges")
             .replace("0 0 0 1 failure", "0 2 0 1 failure")
             .replace("6162616261 input@", "input <_"))
    compare_walk(graph, [b"61626162", b"616162", b"FF6162", b"6162zy", b"ff00"])
    for seed in ("-1 pos# 1 state#", "7 pos# 2 state#", "1 pos# 4 state#", "5 pos# 3 state#"):
        compare_walk(walked.replace("0 pos# 0 state#", seed), [b""])
    checked = counted.replace("1 <--!", "7 <--!")
    install(app, execute(compiler, checked.encode()))
    failure = run([app], input=b"616261zz", cwd=work, capture_output=True, timeout=5)
    assert (failure.returncode, failure.stdout, failure.stderr) == (7, b"", b"")
    for old, new in [
        ("61 62 61 {}", "61 6 61 {}"), ("61 62 61 {}", "61 0z 61 {}"),
        ("0 1 2 3 bases", "0 9 2 3 bases"), ("1 2 3 edges", "1 2 4 edges"),
        ("0 0 0 1 failure", "0 2 1 1 failure"), ("0 0 0 1 stops", "0 0 1 stops"),
        ("0 0 0 1 stops", "0 0 0 1 failure"), ("input <_", "input <_ 9 bases l"),
        ("stops pos state", "stops pos pos"), ("labels bases edges", "labels edges bases"),
        ("input <_", "input <_ 1 input#"), ("1 <--!", "1 <--?"),
        ("pos~ prev#", "⟨labels⟩private pos~ prev#"), ("0 pos#", "0 pos# 7 pos@"),
    ]:
        assert old in counted
        execute(compiler, counted.replace(old, new).encode(), 2)
    print("Byte walks, overlap, duplicate labels, fallback, invalid hex and cursor preservation passed")

    # Same initial bytes, width and last byte force a collision.
    # A command can also name a slot without hiding the operation.
    compare_program(("std/core.s. 3 area# 7 aria# 8 arαa# 9 arβa# 4 +# "
                     "area~ aria~ add > arαa~ arβa~ add +~ add >").encode())
    for invalid in ("ar~a", "ar⟨a"):
        execute(compiler, f"std/core.s. 3 area# 9 {invalid}# area~ >".encode(), 2)
    print("Colliding stems, validation, command bindings and Unicode names passed")

    def law_source(name):
        return (root / f"examples/law-{name}.s").read_text()

    def check_law(source, period, covered, arm=("{overflow}", "{different}")):
        # Changing just the discarded arm must leave the entire image intact.
        image = execute(compiler, source.encode())
        changed = execute(compiler, source.replace(*arm).encode())
        assert (image == changed) == covered, source
        install(app, image)
        example.write_text(source)
        for argc in range(2 * period):
            args = ["x"] * argc
            expected = check_output([cli, "run", example, *args], cwd=work, timeout=5)
            assert check_output([app, *args], cwd=work, env={"PATH": ""}, timeout=5) == expected, (source, argc)

    for name, period in [("derived", 6), ("strips", 20), ("mixed", 12), ("product", 12),
                         ("product-regions", 12), ("scaled", 12), ("interval", 12), ("remainder", 12)]:
        check_law(law_source(name), period, True)
    check_law(law_source("call"), 16, True)
    nested = law_source("nested")
    check_law(nested, 8, True)
    check_law(nested.replace("x 0 7", "x 0 6"), 8, False)
    check_law(nested.replace("x#\ncurve.", "x# 9 x#\ncurve."), 8, False)
    # A helper with no arithmetic can write without replacing the result.
    check_law(nested.replace("{pair.", "{42 flag#} mark$\n{pair. mark.") + "flag~ >", 8, True)

    def call_chain(depth):
        helpers = ["{x~ 1 +} step1$"]
        helpers.extend(f"{{step{i}.}} step{i+1}$" for i in range(1, depth))
        return " ".join(helpers) + (
            f" {{bounded}} {{x 0 2}} {{step{depth}. =~ 4 <<}} law "
            f"argc~ 3 % =~ x# step{depth}. =~ 4 << {{fits}} >? // {{overflow}} >! //"
        )

    check_law(call_chain(16), 3, True)
    for invalid in [
        call_chain(17), nested.replace("115", "114"),
        nested.replace("square.", "missing."), nested.replace("square.", "pair."),
        nested.replace("square.", "curve."), nested.replace("square.", "2 square."),
        nested.replace("x~ x~ *", "=~ x~ *"), nested.replace("x~ x~ *", "missing~ x~ *"),
        nested.replace("square$", "square$ {x~ 1 +} square$"),
    ]:
        execute(compiler, invalid.encode(), 2)
    print("Nested calls, repeated writes, depth limit and unresolved calls passed")
    derived = law_source("derived")
    visible = derived.replace("{x~ y~ -}", "{x~ y~ - =~ observed#}") + "observed~ >"
    check_law(visible, 6, True)
    check_law(visible.replace("99 raw#", "99 raw# 55 x#"), 6, False)
    check_law(derived.replace("x 1 11", "x 1 10"), 6, False)
    check_law(derived.replace("raw~ 1 +", "raw~ 3 +"), 6, False)
    check_law(law_source("product-regions").replace("x 3 4", "x 3 3"), 12, False)
    # The axes individually cover every input but the two strips omit cross pairs.
    check_law(law_source("strips").replace("x 0 1 y 0 4", "x 0 1 y 0 2")
              .replace("y 0 4 x 2 3", "y 3 4 x 2 3"), 20, False)
    for invalid in [
        derived.replace("=~ 6 <<", "=~ 4 <<", 1),
        derived.replace("=~ y~ <<", "=~ -6 <<"),
        derived.replace("x 1 11 y", "x 1 11 x"),
        derived.replace("x~ raw~ - =~ y#", ""),
        derived.replace("{x~ y~ -}", "{unknown~ y~ -}"),
        derived.replace("gap. =~ 6 << {fits}", "gap. =~ 5 << {fits}"),
        derived.replace("argc~ 6", "argc~ 65537"),
        derived.replace("raw~ 1 +", "raw~ 2147483647 +"),
        law_source("remainder").replace("fast~ 1 +", "fast~ 2 - =~ mid# mid~ mid~ *"),
    ]:
        execute(compiler, invalid.encode(), 2)
    print("Law regions, guarded tuples, visible writes, rebindings and variable divisors passed")
    scoped_law = law_source("scoped")
    check_law(scoped_law, 16, True)
    check_law(scoped_law.replace(":sample~ x#", "19 x#"), 16, False)
    check_law(scoped_law.replace("7 twice", "20 x@ 7 twice"), 16, False)
    check_law(scoped_law.replace("7 twice", "20 :x@ 7 twice"), 16, True)
    check_law(scoped_law + "3 x# square. observed~ >", 16, True)
    check_law("std/core.s. 9 first@ " + nested, 8, False)
    check_law("std/core.s. 9 foo@ 2 foo# " + nested + "foo~ >", 8, True)
    for invalid in [
        scoped_law + "missing.", scoped_law.replace("7 twice", "7 unknown"),
        scoped_law.replace(":sample~ x#", ":unknown~ x#"),
        scoped_law.replace("square.", ":square."), scoped_law.replace("curve.", "bad."),
    ]:
        execute(compiler, invalid.encode(), 2)
    choice = law_source("choice")
    arms = ("{42}", "{37}")
    check_law(choice, 8, True, arms)
    check_law(choice.replace("x 0 7", "x 0 6"), 8, False, arms)
    check_law(choice.replace("argc~ 8", "argc~ 9"), 9, False, arms)
    check_law(choice.replace("{observed~ twice}", "{x~ 4 lt {3} {7} if}"), 8, True, arms)
    for bad in ("{missing~}", "{absent}", "{1 2}", "{}"):
        execute(compiler, choice.replace("{42}", bad).encode(), 2)
    sequence = law_source("sequence")
    def check_sites(source, coverage, period=4):
        for suffix, covered in zip("ABC", coverage, strict=True):
            check_law(source, period, covered, ("{miss" + suffix + "}", "{other}"))

    guarded = (root / "examples/guarded-law.s").read_text()
    # Check the original compact spelling and a guarded-only gap.
    check_law(guarded, 2, True)
    narrow = guarded.replace("x# gain. =~ 766 <<=", "x# gain. =~ 256 <<")
    check_law(narrow, 2, False)
    for argc in (84, 85, 255, 256):
        args = ["a"] * argc
        assert check_output([app, *args]) == check_output([cli, "run", example, *args], cwd=work)

    multiple = law_source("promises")
    check_sites(multiple, (True, True, True))
    check_sites(multiple.replace("x 4 5", "x 4 4"), (True, True, False))
    check_sites(multiple.replace("x 1 4", "x 1 3"), (True, False, False))
    check_sites(multiple.replace("x 0 3", "x 0 2"), (False, False, False))
    check_sites(multiple.replace("std/core.s.", "std/core.s. 23 x@"), (False, False, False))
    # A true declaration cannot hide another declaration's counterexample.
    for bad in (multiple.replace("6 <<=", "3 <<=", 1),
                multiple.replace("step. =~ 6 <<=", "step. =~ 6 ==", 1),
                multiple.replace("step. =~ 6 <<= {third}", "step. =~ 8 <<= {third}")):
        execute(compiler, bad.encode(), 2)
    print("Independent promises, compact arms, exact bounds and changing script targets passed")

    check_sites(sequence, (True, True, True))
    check_sites(sequence.replace("x~ 1 add", "=~ 1 add"), (True, True, True))
    check_sites(sequence.replace("x~ 1 add", "x~ 2 add"), (True, True, False))
    check_sites(sequence.replace("x~ 1 add", "x~ 6 add"), (True, False, False))
    check_sites(sequence.replace("x~ 1 add", "argc~ 5 mod inc"), (True, True, True), 20)
    check_sites(sequence.replace("std/core.s.", "std/core.s. 15 x@"), (False, False, False))
    late_memory = sequence.replace("std/core.s.", "std/core.s. 20 z@").replace("x~ 1 add", "1 z# z~ inc")
    check_sites(late_memory, (True, False, False))
    final_choice = sequence.replace("{third} >? // {missC} >! //", "{x~ inc} {91} if >")
    check_law(final_choice, 4, True, ("{91}", "{92}"))
    for malformed in ("missing~ inc", "x~ unknown", "x~ 1 inc", "x~ add"):
        execute(compiler, sequence.replace("x~ 1 add", malformed).encode(), 2)
    feedback = law_source("feedback")
    second_arm = ("{missB}", "{other}")
    check_law(feedback, 3, True, ("{99}", "{98}"))
    check_law(feedback, 3, True, second_arm)
    check_law(feedback.replace("3 mod", "4 mod"), 4, False, second_arm)
    check_law(feedback.replace("if x#", "if :held# :held~ x#"), 3, True, second_arm)
    check_law(feedback.replace("if x#", "if x# 15 x#"), 3, False, second_arm)
    check_law(feedback.replace("std/core.s.", "std/core.s. 18 x@"), 3, False, second_arm)
    check_law(feedback.replace("{x~ twice}", "{x~}").replace("if x#", "if twice x#"),
              3, True, second_arm)
    binary = feedback.replace("1 frame :v@ :v~ 2", "2 frame :b@ :v@ :v~ :b~")
    check_law(binary.replace("x~ twice", "x~ 2 twice"), 3, True, second_arm)
    visible = feedback.replace(":v~ 2 mul", ":v~ seen# :v~ 2 mul")
    check_law(visible.replace("if x#", "if x# seen~ x#") + "seen~ >", 3, True, second_arm)
    check_law(feedback.replace("{x~ twice}", "{x~ 2 lt {1} {3} if}"), 3, True, second_arm)
    paths = law_source("paths")
    check_law(paths, 3, True, second_arm)
    # A skipped calculation consumes proof fuel but cannot fail a live path.
    for inactive in ("{9 0 mod}", "{2147483647 inc}"):
        check_law(paths.replace("{10}", inactive), 3, True, second_arm)
    # A read inside the second segment still needs the final writer scan.
    branch_read = paths.replace("argc~", "2 bound# argc~").replace("{5}", "{bound~}")
    check_law(branch_read, 3, True, second_arm)
    check_law(branch_read.replace("std/core.s.", "std/core.s. 10 bound@"), 3, False, second_arm)
    third = paths.replace("{second} >? // {missB} >! //",
                          "{x~ 4 lt {3} {5} if} {8} if x# step. =~ 9 << {third} >? // {missB} >! //")
    check_law(third, 3, True, second_arm)
    # Each of the three active paths must independently establish coverage.
    for value in ("1", "3", "5"):
        check_law(paths.replace("{" + value + "}", "{10}"), 3, False, second_arm)
    check_law(paths.replace("3 mod", "4 mod"), 4, False, second_arm)
    check_law(paths.replace("std/core.s.", "std/core.s. 10 x@"), 3, False, second_arm)
    exit_path = paths.replace(":v~ 2 lt {1} {3} if", "7 :v~ 1 eq <-? // :v~")
    check_law(exit_path, 3, True, second_arm)
    check_law(exit_path.replace("7 :v~", "8 :v~"), 3, False, second_arm)
    execute(compiler, paths.replace("{10}", "{unbound~}").encode(), 2)
    print("Nested paths, conditional numeric frames and per-arm coverage passed")

    frames_law = law_source("frames")
    check_law(frames_law, 3, True, second_arm)
    check_law(frames_law.replace("3 mod", "4 mod"), 4, False, second_arm)
    check_law(frames_law.replace("if x#", "if x# 11 x#"), 3, False, second_arm)
    check_law(frames_law.replace("'shift' ><", "shift$").replace("1 shift ", "1 shift. "),
              3, True, second_arm)
    pair_result = frames_law.replace(":next~ seen# :next~", ":next~ seen# :next~ :value~")
    check_law(pair_result.replace("1 shift :value~ add", "1 shift add"), 3, True, second_arm)

    # Both calls use the same private slots. Read the second write after
    # dropping the returned number, then rebind the input to the next step.
    twice = frames_law.replace("1 shift :value~ add", "1 shift 2 shift")
    check_law(twice.replace("if x#", "if x# seen~ x#"), 3, True, second_arm)
    observed = frames_law.replace("1 shift :value~ add", "6 shift drop 1")
    check_law(observed, 3, True, second_arm)
    check_law(observed.replace("if x#", "if x# seen~ x#"), 3, False, second_arm)
    selected = frames_law.replace(":value~ 1 shift :value~ add",
                                  ":value~ :value~ 2 lt {1 shift} {2 shift} if")
    check_law(selected, 3, True, second_arm)
    check_law(selected.replace("2 shift", "6 shift"), 3, False, second_arm)
    again = frames_law.replace("if x#", "if x# step. =~ 9 << {x~ combine} {99} if x#")
    check_law(again, 3, False, second_arm)

    # Only the inner frame reads delta. Its prior binding can be unknown
    # to the proof, or memory can override an apparently covered number.
    external = frames_law.replace(":by~ add", "delta~ add")
    numeric = external.replace("argc~", "1 delta# argc~")
    check_law(numeric, 3, True, second_arm)
    check_law(numeric.replace("std/core.s.", "std/core.s. 10 delta@"), 3, False, second_arm)
    check_law(numeric.replace("std/core.s.", "std/core.s. 10 other@ 4 other#"), 3, True, second_arm)
    for binding in ("2 delta#", "10 delta@"):
        check_law(external.replace("std/core.s.", "std/core.s. " + binding), 3, False, second_arm)
    execute(compiler, external.encode(), 2)
    execute(compiler, frames_law.replace(":by~ add", ":missing~ add").encode(), 2)
    early_call = frames_law.replace(":value~ :by~ add", "2 :by~ 1 eq <-? // :value~ :by~ add")
    check_law(early_call.replace("x~ seen~ >", "x~ >"), 3, True, second_arm)
    check_law(frames_law.replace(":value~ :by~ add", ":by~ > :value~ :by~ add"),
              3, False, second_arm)
    # Unknown products retain runtime checks, even on a later call.
    large = frames_law.replace(":by~ add", "50000 mul 50000 mod")
    check_law(large, 3, False, second_arm)
    overflowing = frames_law.replace(":by~ add", "2147483647 add")
    install(app, execute(compiler, overflowing.encode()))
    assert execute(app, b"", 2).startswith(b"integer overflow")
    print("Nested numeric frames, private parameters, writes, mixed reads and fallback passed")

    returns = law_source("returns")
    for sense in ("<-?", "<-!"):
        guarded = returns.replace("<-?", sense)
        check_law(guarded, 3, True, second_arm)
        check_law(guarded.replace("2 :value~ 2", "9 :value~ 2"), 3, False, second_arm)
        observed = guarded.replace("if x#", "if x# seen~ x#")
        check_law(observed, 3, True, second_arm)
        check_law(observed.replace("6 seen#", "9 seen#"), 3, False, second_arm)
        check_law(observed.replace(":next~ seen#", "9 seen#"), 3, False, second_arm)
    pair = returns.replace("2 :value~ 2", "2 :value~ :value~ 2")
    pair = pair.replace("seen# :next~", "seen# :next~ :value~").replace("shift :value~ add", "shift add")
    check_law(pair, 3, True, second_arm)
    outer = returns.replace("shift :value~ add", "shift :value~ 1 eq <-? // 3")
    check_law(outer, 3, True, second_arm)
    check_law(outer.replace("// 3", "// 10"), 3, False, second_arm)
    # A nonzero guard target invokes a named script. It cannot pop the frame.
    named = returns.replace("{1 frame", "{8 seen#} mark$ {1 frame", 1)
    named = named.replace("2 :value~ 2 eq <-?", ":value~ 2 eq mark.?")
    check_law(named, 3, False, second_arm)
    print("Both guarded return senses, nested writes, multiple results and named guards passed")

    def frame_chain(depth, fanout):
        definitions = ["{1 frame :v@ :v~ endframe} 'op1' ><"]
        for level in range(2, depth + 1):
            calls = f" op{level - 1}" * fanout
            definitions.append(f"{{1 frame :v@ :v~{calls} endframe}} 'op{level}' ><")
        entry = frames_law[frames_law.index("{x~ 1 +"):]
        entry = entry.replace("x~ combine", f"x~ op{depth}").replace("x~ seen~ >", "x~ >")
        return "std/core.s. " + " ".join(definitions) + " " + entry

    check_law(frame_chain(16, 1), 3, True, second_arm)
    # A skipped graph with four calls per level must stay compact.
    # Executing it spends the shared budget even though bodies are reused.
    graph = frame_chain(16, 4)
    check_law(graph.replace("x~ op16", "x~ 0 lt {x~ op16} {x~} if"), 3, True, second_arm)
    guarded_graph = graph.replace(":v~ op15", ":v~ :v~ 0 gt <-? // :v~ op15")
    check_law(guarded_graph, 3, True, second_arm)
    for too_deep_or_expensive in (frame_chain(17, 1), graph, guarded_graph.replace("0 gt", "0 lt")):
        assert execute(compiler, too_deep_or_expensive.encode(), 2).strip() == b"law proof budget exceeded"
    print("Active frame depth, skipped call graphs and shared proof fuel passed")
    check_law(feedback.replace("{second} >? // {missB} >! //", "{x~ inc} {100} if >"),
              3, True, ("{100}", "{101}"))
    execute(compiler, feedback.replace("{99}", "{unknown~}").encode(), 2)
    print("Choice feedback through unary and binary frames, writes and mixed inputs passed")
    print("Repeated law sites, prior writes, core arithmetic and later misses passed")
    print("Scoped law continuations, numeric choices, private slots and memory precedence passed")

    compare_program((root / "examples/private.s").read_bytes())
    for program in [
        "{ ⟨tally⟩private tally; tally~ > } step$ step. step.",
        "{ :i; :i~ i~ > } next$ 8 i# next. next. i~ >",
        "{ ⟨first second⟩private 4 first# first~ 5 + =~ second# :second~ > } pair$ pair.",
        "{ ⟨number⟩private -2147483648 number# {result ~number~} > } show$ show.",
        "{ ⟨x⟩private 7 x# 1 1 == x;! // x~ > } test$ test.",
        "{ ⟨temp⟩private temp; temp~ > turn; turn~ 3 == <-? // step.. } step$ 0 turn# step.",
        "⟨tally⟩private 12 tally# tally~ > {tally} >",
    ]:
        compare_program(program.encode())
    for invalid in [
        "missing~ >", "{ never~ > } print$ print.", "⟨⟩private 1 >",
        "⟨item item⟩private 1 >", "⟨argc⟩private 1 >", "⟨:x⟩private 1 >",
        "⟨x⟩private ⟨y⟩private 1 >", "1 x# ⟨x⟩private x~ >",
        "{ ⟨x⟩private x~ > } test$ 4 x# test.",
        "{ ⟨helper⟩private { 1 > } helper$ helper. } test$ test. helper.",
        "{ ⟨x⟩private later. } early$ { 1 > } later$ early.",
    ]:
        execute(compiler, invalid.encode(), 2)

    # A pass to a sibling reuses the caller's return address. Exercise
    # both branches of the cycle, then go well past the process stack limit.
    couriers = (root / "examples/tail-calls.s").read_bytes()
    for deliveries in (0, 1, 2, 13, 14, 1000):
        compare_program(couriers, f"{deliveries}\n".encode())
    assert execute(app, b"10000001\n").split() == [b"5000001", b"5000000"]
    # The closing transfer loads the shared register set once.
    # No slot or presence traffic belongs inside this back edge.
    def register_cycle(image, starts_with=None):
        first = image.find(bytes.fromhex("44 8b 85"))
        if first < 0:
            return False
        stores = image.find(bytes.fromhex("44 89 85"), first)
        if stores < 0:
            return False
        for at in range(first, stores):
            if image[at] == 0xe9 or (image[at] == 0x0f and 0x80 <= image[at+1] <= 0x8f):
                end = at + (5 if image[at] == 0xe9 else 6)
                target = end + int.from_bytes(image[end-4:end], "little", signed=True)
                if first < target < at:
                    loop = image[target:end]
                    assert all(bytes.fromhex(code) not in loop for code in
                               ("8b 85", "89 85", "8b 8d", "80 bd", "c6 85", "ff 85"))
                    if starts_with is not None:
                        assert loop.startswith(bytes.fromhex(starts_with)), loop[:28].hex()
                    return True
        return False

    # The closing transfer proves the first return cannot fire. Land
    # on the decrement, retaining the guard on the original entry.
    assert register_cycle(app.read_bytes(), "41 83 e8 01")
    for guard, transfer in ((b"0 gt <-!", b"0 le westward..!"),
                            (b"0 le <-?", b"0 gt westward..?")):
        variant = couriers.replace(b"0 le <-?", guard, 1).replace(b"0 gt westward..?", transfer)
        for entry in (b"westward.", b"eastward."):
            compare_program(variant.replace(b"\nwestward.\n", b"\n" + entry + b"\n"), b"41\n")
            assert register_cycle(app.read_bytes(), "41 83 e8 01")
    # A matched pair advances both counters by half the remaining
    # distance. The checked loop handles the last turn and any overflow.
    def paired(image):
        return bytes.fromhex("d1 e8 44 89") in image

    assert paired(app.read_bytes())
    for start in (-17, -1, 0, 1, 2, 3, 17, 18):
        for entry in (b"westward.", b"eastward."):
            variant = couriers.replace(b"\nwestward.\n", b"\n" + entry + b"\n")
            compare_program(variant, f"{start}\n".encode())
            assert paired(app.read_bytes())
    # Both the core temporary and the plain three-slot form are observable.
    direct = couriers.replace(b"remaining~ dec", b"remaining~ 1 - =~")
    for bound_value in (-129, -4, 0, 127, 128):
        raw = direct.replace(b"remaining~ 0", f"remaining~ {bound_value}".encode())
        raw = raw.replace(b"0 west# 0 east#", b"-9 west# 19 east#") + b" remaining~ >"
        compare_program(raw, f"{bound_value+31}\n".encode())
        assert paired(app.read_bytes())
    saved = direct.replace(b"=~ remaining#", b"=~ prior# prior~ remaining#") + b" prior~ >"
    for n in (4, 5, 6, 7):
        compare_program(saved, f"{n}\n".encode())
        assert paired(app.read_bytes())
    # The span is larger than INT_MAX. Avoid iterating billions of
    # times in the interpreter, and verify the exact boundary result.
    wide = direct.replace(b"remaining~ 0", b"remaining~ -2147483648")
    wide = wide.replace(b"0 west# 0 east#", b"-1 west# 0 east#") + b" remaining~ >"
    install(app, execute(compiler, wide))
    assert paired(app.read_bytes())
    assert execute(app, b"2147483647\n").split() == b"2147483647 2147483647 -2147483648".split()
    for slot in (b"west", b"east"):
        almost = couriers.replace(b"0 " + slot + b"#", b"2147483644 " + slot + b"#")
        compare_program(almost, b"6\n")
        assert paired(app.read_bytes())
        assert execute(app, b"8\n", 2) == b"integer overflow or invalid divisor\n"
    for variant in (couriers.replace(b"east;", b"west;"),
                    direct.replace(b"remaining~ 1 -", b"remaining~ 2 -", 1),
                    couriers.replace(b"0 le", b"1 le", 1),
                    couriers.replace(b"0 gt", b"1 gt"),
                    couriers.replace(b"west;", b"west; west;")):
        compare_program(variant, b"25\n")
        assert not paired(app.read_bytes())
    # Matching resolved slots work for a runtime bound too.
    bound = couriers.replace(b"remaining~ 0", b"remaining~ limit~")
    bound = bound.replace(b"0 west#", b"4 limit# 2 other# 0 west#")
    compare_program(bound, b"40\n")
    assert register_cycle(app.read_bytes(), "41 83 e8 01") and paired(app.read_bytes())
    compare_program(bound.replace(b"limit~ gt", b"other~ gt"), b"40\n")
    assert register_cycle(app.read_bytes(), "44 89 c0") and not paired(app.read_bytes())

    # A read-only scalar consumes R9D and can move the last counter
    # into ESI. The copy, both counters and the bound must be distinct.
    runtime = bound.replace(b"4 limit#", b"limit <_") + b" remaining~ limit~ >"
    for source in (runtime, runtime.replace(b"remaining~ dec", b"remaining~ 1 - =~")):
        for start, stop in ((0, 0), (-9, -12), (5, 7), (39, 4), (40, 4)):
            for entry in (b"westward.", b"eastward."):
                variant = source.replace(b"\nwestward.\n", b"\n" + entry + b"\n")
                compare_program(variant, f"{start}\n{stop}\n".encode())
                assert paired(app.read_bytes()) and bytes.fromhex("44 29 c8 d1 e8") in app.read_bytes()
    install(app, execute(compiler, runtime.replace(b"0 west#", b"-1 west#")))
    assert execute(app, b"2147483647\n-2147483648\n").split() == [
        b"2147483647", b"2147483647", b"-2147483648", b"-2147483648"]
    for slot in (b"west", b"east"):
        near = runtime.replace(b"0 " + slot + b"#", b"2147483644 " + slot + b"#")
        compare_program(near, b"10\n4\n")
        assert paired(app.read_bytes())
        assert execute(app, b"12\n4\n", 2) == b"integer overflow or invalid divisor\n"
    for changed in (runtime.replace(b"limit~", b"west~"),
                    runtime.replace(b"limit~", b"east~"),
                    runtime.replace(b"limit <_", b"0 limit# limit <_"),
                    runtime.replace(b"limit~ le", b"other~ le", 1),
                    runtime.replace(b"east;", b"east; other;")):
        compare_program(changed, b"29\n4\n")
        assert not paired(app.read_bytes())
    aliased_copy = runtime.replace(b"remaining~ dec", b"remaining~ 1 - =~ limit# limit~")
    aliased_copy = aliased_copy.replace(b"limit <_", b"bound <_ bound~ limit#")
    compare_program(aliased_copy, b"29\n4\n")
    assert not paired(app.read_bytes())
    fail = runtime.replace(b"west;", b"west; limit~ 0 % =~ other#")
    install(app, execute(compiler, fail))
    assert not paired(app.read_bytes())
    assert execute(app, b"4\n4\n").split() == [b"0", b"0", b"4", b"4"]
    assert execute(app, b"5\n4\n", 2) == b"integer overflow or invalid divisor\n"
    print("Stable runtime bounds, both register layouts, aliases and checked fallback passed")
    # A later guard with another bound, slot or sense cannot discharge
    # the header. The last turn can return before the decrement.
    for close in (b"-1 gt", b"0 ge", b"east~ 0 gt"):
        test = couriers.replace(b"remaining~ 0 gt westward..?",
                                (close if b"~" in close else b"remaining~ " + close) + b" westward..?")
        compare_program(test, b"40\n")
        assert register_cycle(app.read_bytes(), "41 83 f8 00")
    # An observable operation before the guard must execute on every lap.
    leading = couriers.replace(b"{ remaining~", b"{ calls; remaining~", 1)
    leading = leading.replace(b"0 west#", b"0 calls# 0 west#") + b" calls~ >"
    compare_program(leading, b"33\n")
    assert register_cycle(app.read_bytes(), "41 ff c0")
    # Enter in the middle, take both return senses and observe each
    # counter after a second invocation that starts at another member.
    relay = ("{ left~ 0 >> <-! // left~ 1 - =~ left# red; greenway.. } redway$ "
             "{ left~ 0 == <-? // left~ 1 - =~ left# green; blueway.. } greenway$ "
             "{ left~ 0 == <-? // left~ 1 - =~ left# blue; left~ 0 == redway..! } blueway$ "
             "0 red# 0 green# 0 blue# 17 left# blueway. red~ green~ > blue~ left~ > "
             "10 left# greenway. red~ green~ > blue~ left~ >")
    compare_program(relay.encode())
    assert register_cycle(app.read_bytes())
    # The first call starts at the last member with no writer yet
    # for value. The next lap may initialize it, return or fail.
    late = ("std/core.s. { left~ 0 == <-? // value~ 1 + =~ value# left~ 1 - =~ left# b.. } a$ "
            "{ seen; a.. } b$ 0 seen# 0 left# b. seen~ > 3 left# "
            "5 value# b. seen~ value~ >")
    compare_program(late.encode())
    assert register_cycle(app.read_bytes())
    install(app, execute(compiler, late.replace("0 left#", "1 left#").encode()))
    assert execute(app, b"", 2) == b"uninitialized binding\n"
    # Both signed overflow and division failure occur after the cold lap.
    for update, start in (("total;", 2147483646), ("total~ 3 * =~ total#", 300000000),
                          ("total~ turn~ % =~ total#", -23)):
        raw = (f"std/core.s. {{ {update} b.. }} a$ {{ turn~ 1 - =~ turn# turn~ -1 >> a..? }} b$ "
               f"1 turn# {start} total# a. total~ >")
        install(app, execute(compiler, raw.encode()))
        assert register_cycle(app.read_bytes())
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    # Test the signed immediate boundaries, the generic operand path
    # and the extra live destination produced by a core update.
    for delta in (-129, -128, -1, 0, 1, 127, 128):
        body = (f"{{ mark~ {delta} + =~ prior# prior~ mark# b.. }} a$ "
                "{ turn; turn~ 5 << a..? } b$ 0 turn# 9 mark# a. mark~ prior~ >")
        compare_program(body.encode())
    for update, start in (("1 +", 2147483646), ("1 -", -2147483647),
                          ("-128 +", -2147483520), ("-128 -", 2147483519)):
        body = (f"std/core.s. {{ total~ {update} =~ total# b.. }} a$ "
                f"{{ turn; turn~ 3 << a..? }} b$ 0 turn# {start} total# a. total~ >")
        install(app, execute(compiler, body.encode()))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    # An immediate update changes the residue table as well as the
    # bounds. The second lap reaches 2 * (1 + 1) and must overflow.
    shifted = (b"std/core.s. { turn~ 2 % =~ tmp# visits; tmp~ 1 + =~ tmp# "
               b"tmp~ 2 * =~ twice# twice~ 2147483644 + =~ value# b.. } a$ "
               b"{ turn; turn~ 3 << a..? } b$ 0 turn# 0 visits# a. value~ >")
    install(app, execute(compiler, shifted))
    assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    # Six slots fit, including ESI and EDI. A seventh, a mixed bank,
    # or an observable call keeps ordinary transfer semantics.
    for width in (5, 6):
        names = "uvwxyz"[:width]
        steps = " ".join(f"{name};" for name in names)
        seed = " ".join(f"0 {name}#" for name in names)
        result = " ".join(f"{name}~ >" for name in names)
        raw = (f"{{ {steps} b.. }} a$ {{ turn; turn~ 7 == a..! }} b$ "
               f"{seed} 0 turn# a. {result} turn~ >")
        compare_program(raw.encode())
        assert register_cycle(app.read_bytes()) == (width == 5)
    for raw in ("std/core.s. { k; b.. } a$ { j; j~ 5 << a..? } b$ 0 j# 0 k# 7 k@ a. k~ j~ >",
                "{ k~ > } show$ { k; show. b.. } a$ { k~ 4 << a..? } b$ 0 k# a.",
                "{ k; c.. } a$ { 2 > } b$ { k~ 3 << a..? } c$ 0 k# a. k~ >"):
        compare_program(raw.encode())
        assert not register_cycle(app.read_bytes())
    print("Register cycles, partial entry, visible exits, checked failures and fallbacks passed")

    for prefix in ("", "std/core.s. "):
        for body in [
            "{ b.. } a$ { c.. } b$ { 7 > } c$ a.. 8 >",
            "{ c.. } a$ { 1 2 == c..! // } b$ { 9 > } c$ a. b.",
            "{ 1 2 == c..? } a$ { 5 > } c$ a. 6 >",
            "{ 3 > } print$ { print. b.. } a$ { 4 > } b$ a.",
            "{ k; k~ 3 == a..! } a$ 0 k# a. k~ >",
        ]:
            compare_program((prefix + body).encode())
        for invalid in [
            "{ later. } early$ { 1 > } later$ early.",
            "{ b.. } a$ a. { 2 > } b$",
            "{ 1 1 == b...? } a$ { 2 > } b$ a.",
            "{ missing.. } a$", "{ 1 2 == missing..? } a$",
            "{ b.. } a$ { 2 > } b$ { 3 > } b$ a.",
            "{ b.. } a$ { a. } b$ a.",
            "{ b.. } a$ { 1 2 == a.? // } b$ a.",
            "{ b.. 2 > } a$ { 3 > } b$ a.",
            "{ 0 0 == b..? // 2 > } a$ { 3 > } b$ a.",
        ]:
            execute(compiler, (prefix + invalid).encode(), 2)
    compare_program(("{ ⟨x⟩private x; x~ > k; b.. } a$ "
                     "{ ⟨x⟩private x; x~ > k~ 3 << a..? } b$ "
                     "0 k# 8 x# a. x~ >").encode())
    for invalid in [
        "{ ⟨b⟩private b.. } a$ { 1 > } b$ a.",
        "{ 2 > } b$ { 1 frame :x@ b.. endframe } a$ 1 a..",
        "{ b.. } a$ { 1 frame :x@ :x~ endframe } b$ a.",
        "{ 1 frame :x@ :x~ endframe } b$ { 1 1 == b..? } a$ a.",
        "{ { later.. } early$ early. } outer$ { 1 > } later$ outer.",
    ]:
        execute(compiler, ("std/core.s. " + invalid).encode(), 2)
    print("Forward passes, guarded cycles, private resets and ten million transfers passed")

    for body in [
        "{ ⟨x⟩private row 0 :x [l] x~ > } readit$ 2 row l 7 x# readit. x~ >",
        "{ row :size #l :size~ > } readit$ 2 row l 7 size# readit. size~ >",
        "{ 9 :x# row 2 :x [l] :x~ > } readit$ 2 row l readit.",
        "{row 0 :add [l] :add~ >} readit$ 22 row l readit.",
        "9 :a# 10 :b# :a~ :b~ add >",
        "{1 frame :i@ row :i~ :item [l] :item~ endframe} 'at' >< "
        "3 4 row l 11 item# 0 at 1 at add > item~ >",
    ]:
        compare_program(("std/core.s. " + body).encode())
    compare_program(b"{ :value <_ :value~ > } readit$ 9 value# readit. value~ >", b"6\n")
    for invalid in ["3 :item l", ":item >", "row 0 :item [l] item~ >", ":item"]:
        execute(compiler, ("std/core.s. " + invalid).encode(), 2)
    print("Explicit local list and input destinations, shadowing and misses passed")

    # Unframed words see earlier declarations and share the active line.
    for body in [
        "{dup mul} 'sq' >< 4 sq >",
        "{x@ {~x~} inc} 'increase' >< 4 increase > x~ >",
        "{ :x@ :x~ inc } 'up' >< 7 :x# 4 up > :x~ >",
        "{ 1 } 'one' >< one inc >",
        "{dup mul} 'sq' >< {1 frame :x@ :x~ sq endframe} 'quad' >< 5 quad >",
        "{dup mul} 'sq' >< {sq swap sq add} 'norm' >< 2 3 norm >",
        "{ :x@ :x~ inc } 'up' >< {1 frame :x@ :x~ up :x~ add endframe} 'twoup' >< 6 twoup >",
        "{dup 0 lt neg?} 'magnitude' >< -7 magnitude >",
        "{dup mul} 'sq' >< {sq swap sq add} 'norm' >< 17 3 4 norm sub >",
        "{ :x@ {~:x~} inc } 'up' >< 7 x# 4 up > x~ >",
    ]:
        compare_program(("std/core.s. " + body).encode())
    for bad in [
        "{later} 'early' >< {inc} 'later' >< 3 early >",
        "{again} 'again' >< 3 again >",
        "{missing} 'bad' >< 3 bad >",
        "{dup mul} 'sq' >< sq >",
        "{5} 'dup' >< 4 dup >",
        "{1 frame :x@ :x~} 'bad' >< 3 bad >",
    ]:
        execute(compiler, ("std/core.s. " + bad).encode(), 2)
    # The scanner interns spellings, including those shared between
    # dotted scripts and words. Exercise both sides of the same slot,
    # across unrelated definitions and a cutoff in a nested expansion.
    declarations = " ".join(f"{{{i}}} 'constant{i}' >< {{{i} >}} constant{i}$"
                            for i in range(256))
    indexed = ("std/core.s. {inc} 'step' >< {step step} 'pair' >< " + declarations
               + " constant0. constant255. constant0 constant255 add pair >")
    compare_program(indexed.encode())
    for extra in ("{late} 'early' >< {inc} 'late' >< 3 early >",
                  "{unknown} 'missing' >< 3 missing >", "unknown.",
                  "{4} 'constant255' >< constant255 >"):
        execute(compiler, ("std/core.s. " + declarations + " " + extra).encode(), 2)
    print("Indexed script and word lookup, lexical dependencies and active lines passed")

    quoted = (root / "examples/quoted-branches.s").read_bytes()
    for value in [-11, -9, 0, 9, 10, 12]:
        compare_program(quoted, f"{value}\n".encode())
    for body in [
        "4 1 2 lt { :v@ :v~ inc } { dec } if >",
        "1 2 lt {2 3} {4 5} if >",
        "1 2 lt 4 {inc} when >",
        "5 x# 1 2 lt {x~ inc} {0} if >",
        "4 1 2 lt {dup mul} when >",
        "1 2 lt -7 abs? inc! >",
        "1 2 lt 7 abs? inc! >",
        "1 2 lt -7 {abs} {neg} if >",
        "1 2 gt -7 {neg} {abs} if >",
        "5 0 1 lt {dup 4 gt {inc} {dec} if} {neg} if >",
        "5 0 1 gt {neg} {dup 4 lt {inc} {dec} if} if >",
        "2 4 1 lt {dup 0 lt {neg} when} {dup 5 gt {inc} unless} if >",
        "3 1 2 lt {dup 4 lt {dup 1 gt {inc} {neg} if} {dec} if} {neg} if >",
        "4 1 2 gt {dup mul} unless >",
        "{ 1 frame :x@ :x~ 0 lt :x~ {neg} when endframe} 'mag' >< -4 mag >",
        "4 1 2 lt {inc} {dec} if >",
        "4 1 2 gt {inc} {dec} if >",
        "4 1 2 gt {inc} when >",
        "4 1 2 lt {inc} unless >",
        "{dup mul} 'square' >< 4 1 2 lt {square inc} {dec} if >",
        "{dup 0 lt {neg} when} 'mag' >< -8 mag >",
        "7 :v# 3 2 1 gt {:v@ :v~ inc} {dec} if > :v~ >",
        "19 3 1 2 lt {inc} {dec} if sub >",
        "2147483647 1 1 eq {dec} {inc} if >",
        "1 2 lt {3} {4} if >",
    ]:
        compare_program(("std/core.s. " + body).encode())
    for bad in [
        "4 1 2 lt {inc} {unknown} if >", "4 1 2 gt {missing} when >",
        "4 1 2 lt {dup} unless >", "4 1 2 lt {inc} {drop} if >",
        "1 2 lt {1} {2 3} if >", "4 1 2 lt {inc} if >",
        "4 1 2 gt {inc} {dec} when >", "4 1 2 lt {inc} {dec} if > _a~ >",
        "7 :x# 1 2 lt {:x~} {0} if >",
        "4 1 2 lt {inc} {dup 0 gt {dup} {inc} if} if >",
        "4 1 2 gt {dup 0 lt {unknown} when} {dec} if >",
    ]:
        execute(compiler, ("std/core.s. " + bad).encode(), 2)
    print("Quoted selectors, isolated locals, inactive arms and complete result lines passed")

    # Import ordinary Slang declarations in source order, including
    # a frame with an early return and an unframed quoted selector.
    leaf = work / "numbers.s"
    derived = work / "derived.s"
    leaf.write_bytes(b"std/core.s. {numeric tools} // {dup mul} 'squared' ><")
    derived.write_bytes(
        b"numbers.s. {1 frame :x@ 0 :x~ 0 lt <-? // :x~ squared endframe} 'positiveSquare' >< "
        b"{positiveSquare dup 10 gt {dec} when} 'adjust' ><")
    use = b"std/core.s. ./derived.s. -7 adjust > 4 adjust > 0 adjust >"
    compare_program(use)
    compare_program(b"std/core.s. {9 >} numbers.s$ numbers.s.")
    leaf.write_bytes(leaf.read_bytes().replace(b"dup mul", b"dup add"))
    compare_program(use)
    install(app, execute(compiler, use))
    leaf.unlink()
    derived.unlink()
    assert execute(app, b"").split() == [b"0", b"8", b"0"]
    execute(compiler, use, 2)
    derived.write_bytes(b"numbers.s.")
    for invalid in (b"./derived.s.", b"numbers.s.", b"../numbers.s.", b"2 >",
                    b"{hidden} >", b"{1 >} hidden$",
                    b"{inc} 'inc' ><", b"missing.s.", b"\xff"):
        leaf.write_bytes(invalid)
        error = execute(compiler, b"std/core.s. derived.s. 3 >", 2)
        if invalid in (b"./derived.s.", b"numbers.s."):
            assert b"cyclic import" in error
    leaf.write_bytes(b"{unknown} 'adjust' ><")
    execute(compiler, b"std/core.s. derived.s. 3 adjust >", 2)
    leaf.write_bytes(b"{step step} 'twice' ><")
    compare_program(b"std/core.s. {inc} 'step' >< numbers.s. 7 twice >")
    execute(compiler, b"std/core.s. numbers.s. {inc} 'step' >< 7 twice >", 2)
    execute(compiler, b"std/core.s. 1 > numbers.s.", 2)
    print("Declarative imports, script precedence, load order, cycles and source removal passed")

    # Load the actual declarations from disk. A changed word keeps
    # its spelling but must produce the result of its new body.
    math = work / "std" / "math.s"
    math.parent.mkdir()
    line = work / "std" / "line.s"
    definitions = (root / "core/std/line.s").read_bytes()
    stats = (root / "examples/list-stats.s").read_bytes()
    execute(compiler, stats, 2)
    line.write_bytes(definitions)
    optional_law = law_source("optional")
    reversed_exits = optional_law.replace("2 3 :value~ 2", "2 3 0 :value~ 2")
    reversed_exits = reversed_exits.replace("2 3 0 :value~ 4", "2 3 :value~ 4")
    for exits in (optional_law, reversed_exits):
        for consumer in ("count", "sum", "product"):
            check_law(exits.replace("samples count", "samples " + consumer), 3, True, second_arm)
        # Presence changes the count even when the last value is zero.
        check_law(exits.replace("samples count", "samples count 5 add"), 3, False, second_arm)
    direct = optional_law.replace("x~ width", "x~").replace("if x#", "if samples count x#")
    check_law(direct, 3, True, second_arm)
    scalar = optional_law.replace("row spill", "3 :unused~ 1 eq <-? // row spill")
    scalar = scalar.replace(":value~ samples count", ":value~ difference sum")
    check_law(scalar.replace("3 mod", "1 mod"), 1, True, second_arm)
    # Only a fully known prefix can justify a list read. The empty
    # case has no tail and the equal samples produce a present zero.
    reached = optional_law.replace("3 mod", "4 mod").replace("samples count", "samples sum")
    def with_list(setup, source=reached):
        return source.replace("std/line.s.", "std/line.s. " + setup)

    for setup in ("row l-", "0 row l", "4 4 row l", "2 1 row l", "3 1 1 row l",
                  "1 row l row l-", "2 row l 1 row l", "3 row l 1 1 row l",
                  "9 row l 4 row 0 l= row l- 2 row l 1 row l",
                  "2 row l 8 scratch# scratch; scratch~ other l 1 row l",
                  "2 row l 7 other l 9 other 0 l= 1 row l",
                  "4 row l 8 other l other l- 4 row l",
                  "7 row l 4 2 row l", "7 4 row l 2 row l",
                  "{ 6 row l } fill$ fill. row l- 2 row l 1 row l",
                  "2 row l 7 other l 0 i# 3 other i~ l= 1 row l"):
        check_law(with_list(setup), 4, True, second_arm)
    for setup in ("", "18 3 row l",
                  "18 row l 2 other l 3 row l",
                  "1 x# x~ row l 1 row l", "3 row l 9 x# x~ row l",
                  "{ 6 row l } fill$ fill. 2 row l 1 row l",
                  "1 row l row spill row gather"):
        check_law(with_list(setup), 4, False, second_arm)
    # Normalize indexes against the length when the store occurs.
    # Replaying writes backward or using the final length changes coverage.
    for setup, covered in (
        ("4 4 row l 8 row 1 l=", True), ("4 row l 1 row 0 l= 1 row l", True),
        ("9 4 row l 6 row 0 l=", True), ("6 4 row l 7 row 0 l=", False),
        ("9 4 row l 7 row 0 l= 6 row 0 l=", True),
        ("9 4 row l 6 row 0 l= 7 row 0 l=", False),
        ("9 row l 6 row -1 l= 4 row l", True), ("9 row l 7 row -1 l= 4 row l", False),
        ("9 4 row l 6 row -2 l=", True), ("9 4 row l 7 row -2 l=", False),
        ("4 4 row l 7 row 2 l=", False), ("4 4 row l 1 row -3 l=", False),
        ("4 row l 1 row 1 l= 4 row l", False),
        ("4 4 row l 1 row -2147483648 l=", False),
        ("4 4 row l 1 row 2147483647 l=", False),
        ("9 1 row l 6 row -2 l= 4 row -1 l= 0 row l", True),
        ("4 4 row l 6 x# x~ row 0 l=", False), ("4 4 row l 0 i# 6 row i~ l=", False),
        ("{ 7 row 0 l= } change$ 4 4 row l change. 6 row 0 l=", False),
        ("{ 7 row 0 l= } change$ 4 4 row l change. row l- 9 4 row l 6 row 0 l=", True),
    ):
        observed = reached + "\nrow lsum >"
        check_law(with_list(setup, observed), 4, covered, second_arm)
    print("Root list replacements, source order, changing lengths and unknown aliases passed")
    # Both iterators must use their own reversed literals, even when
    # their appends alternate and only the final tuple reads both.
    paired = reached.replace("samples sum", "samples sum :first# other spill {sub} fold sum :first~ add")
    for setup, covered in [
        ("2 row l 4 other l 1 row l 3 other l", True),
        ("4 other l 2 row l 1 row l 3 other l", True),
        ("row l- 2 other l 1 other l", True),
        ("7 row l 2 other l 4 2 row l 1 other l", True),
        ("2 row l 4 other l 1 row l 1 other l", False),
        ("4 row l 4 other l 1 row l 3 other l", False),
        ("2 row l 4 other l 1 row l 3 other l 1 other 0 l=", True),
        ("9 row l 7 other l 2 row -1 l= 4 other -1 l= 1 row l 3 other l", True),
        ("9 row l 7 other l 2 row -1 l= 5 other -1 l= 1 row l 3 other l", False),
    ]:
        check_law(with_list(setup, paired), 4, covered, second_arm)
    seeded = ("std/line.s. {1 frame :value@ 8 row spill {sub} fold endframe} 'width' >< "
              + reached[reached.index("{x~ 1 +"):])
    check_law(with_list("1 2 row l", seeded), 4, True, second_arm)
    check_law(with_list("row l-", seeded), 4, False, second_arm)
    # Only the fourth tuple reaches the fold. Its result is five plus
    # the left difference of the updated list, or five on an empty row.
    for change, covered in (
        ("row l-", True), ("12 row l", False), ("8 row 0 l=", False),
        ("6 row 0 l=", True), ("7 row 0 l=", False),
        ("2 row -1 l=", True), ("1 row -1 l=", False),
        ("9 row 0 l= 5 row 0 l=", True), ("5 row 0 l= 9 row 0 l=", False),
        ("row l- 6 row l 4 row l", True), ("row l- 7 row l 4 row l", False),
        ("row l- 4 4 row l 6 row 0 l=", True),
        ("row l- 4 4 row l 7 row 0 l=", False),
        ("3 row l row l- 1 row l", True), ("1 row 2 l=", False),
        ("1 row -3 l=", False), ("6 row 0 l= 9 other l 4 row -1 l=", True),
    ):
        altered = reached.replace(":unused@", ":unused@ " + change)
        observed = altered + "\nrow countAfter #l countAfter~ > row lsum >"
        check_law(with_list("4 4 row l", observed), 4, covered, second_arm)
    # A reached clear starts a fresh list even with an unknown prefix.
    # A batch keeps its source order and the later overwrite wins.
    for batch, covered in (("9 4 3", True), ("9 4 2", False), ("1 4 9", False)):
        altered = reached.replace(":unused@", f":unused@ row l- {batch} row l")
        check_law(with_list("8 start# start~ row l", altered), 4, covered, second_arm)
    # The callback changes a future item in the original list. The
    # running fold reads its snapshot and the caller sees the write.
    mutate = "{1 frame :arg@ 12 row 2 l= :arg~ endframe} 'touch' >< "
    snapshot = reached.replace("{sub}", "{touch sub}") + "\nrow lsum >"
    for initial, covered in (("4 4 0", True), ("9 4 0", False)):
        check_law(with_list(initial + " row l " + mutate, snapshot), 4, covered, second_arm)
    # A second invocation sees a new version, even when the iterator
    # body is linked only once. The first result remains unchanged.
    read_again = reached.replace("samples sum",
                                "samples sum :before# 6 row 0 l= :value~ samples sum :before~ add 5 sub")
    check_law(with_list("4 4 row l", read_again), 4, True, second_arm)
    check_law(with_list("4 4 row l", read_again.replace("6 row 0", "7 row 0")), 4, False, second_arm)
    print("Replayed replacements, ordered appends, clears and traversal snapshots passed")
    rating = law_source("updates")
    check_law(rating, 4, True, ("{over}", "{exceeded}"))
    check_law(rating.replace("2 1 0 scores", "2 2 0 scores"), 4, False, ("{over}", "{exceeded}"))
    logged = law_source("lists")
    for destination in ("history", "corrections"):
        body = logged.replace(":sample~ history l", f":sample~ {destination} l")
        check_law(body, 4, destination == "history", ("{outside}", "{changed}"))

    # Write inside a nested numeric frame, then inspect the mutated
    # list after the proof site. Only reads of that list lose evidence.
    for change in ("other l-", "12 other l", "8 other 0 l=", "8 other :unused~ l=",
                   ":unused~ other l", "8 9 other l"):
        altered = reached.replace(":unused@", ":unused@ " + change)
        observed = altered + "\nother countAfter #l countAfter~ > other lsum >"
        check_law(with_list("4 4 row l 7 2 other l", observed), 4, True, second_arm)
    # A write on a path that exits before the fold must not leak into
    # the tuple that reaches it. Touching the row on that tuple does.
    touch = "{1 frame :arg@ 12 row 0 l= :arg~ endframe} 'touch' >< "
    selective = reached.replace("{1 frame :unused@", touch + "{1 frame :unused@")
    selective = selective.replace(":value~ samples sum",
                                  ":value~ 4 lt {1 touch} {4} if samples sum")
    check_law(with_list("4 4 row l", selective), 4, True, second_arm)
    check_law(with_list("4 4 row l", selective.replace("4 lt {1 touch}", "4 eq {4 touch}")), 4, False, second_arm)
    # A mutation after a completed fold leaves its result available.
    # A second read through the same linked frame sees the changed list.
    after = reached.replace("samples sum", "samples sum :delta# 12 row 0 l= :delta~")
    check_law(with_list("4 4 row l", after), 4, True, second_arm)
    twice = after.replace(":delta~ endframe", ":value~ samples sum :delta~ add 5 sub endframe")
    check_law(with_list("4 4 row l", twice), 4, False, second_arm)
    print("Reached list writes, selected branches and caller-visible list effects passed")
    # Both a repeated call and a changing branch use the same linked
    # body. The result for the first tuple cannot leak into the next.
    repeated = reached.replace("samples sum", "samples sum :first# :value~ samples sum :first~ add 5 sub")
    check_law(with_list("2 1 row l", repeated), 4, True, second_arm)
    failing = with_list("2147483647 -1 1 row l")
    image = execute(compiler, failing.encode())
    assert image != execute(compiler, failing.replace(*second_arm).encode())
    install(app, image)
    assert execute(app, b"") == b"\n second\n 6"
    failure = run([app, "a", "b", "c"], capture_output=True, cwd=work, env={"PATH": ""})
    assert (failure.returncode, failure.stdout, failure.stderr) == (
        2, b"", b"integer overflow or invalid divisor\n")
    print("List evidence, empty and seeded folds, aliasing and intermediate failure passed")

    writes = optional_law.replace("2 3 :value~ 2", "1 seen# 2 3 :value~ 2")
    writes = writes.replace("2 3 0 :value~ 4", "5 seen# 2 3 0 :value~ 4")
    writes = writes.replace("samples count", "samples count seen~ add")
    check_law(writes, 3, False, second_arm)
    check_law(writes.replace("5 seen#", "4 seen#"), 3, True, second_arm)
    print("Optional result proofs, present zero, prefix writes and reached list folds passed")

    iterations = (root / "examples/line-iterations.s").read_bytes()
    for threshold in (-1, 0, 2, 4, 7):
        compare_program(iterations, f"{threshold}\n".encode())
    for body in [
        "1 2 3 {inc} map > 5 6 {inc} map >",
        "-2147483648 0 2147483647 {} map >",
        "1 2 3 {inc} map {add} fold >",
        "1 2 3 {inc} map 2 add add add >",
        "1 2 3 {inc} map count >",
        "1 2 3 {1 gt} filter product >",
        "1 2 3 {2 ge} filter count >",
        "1 2 3 {dup 3 lt} filter >",
        "1 2 3 {9 gt} filter >",
        "1 2 3 {9 gt} filter product >",
        "1 2 3 {inc} map {2 eq} filter sum >",
        "3 -4 5 {dup 0 lt {neg} when} map >",
        "2 4 {dup {inc} map add} map >",
        "3 -1 {dup 0 gt {dup {inc} map add} {neg} if} map >",
        "{inc} map > {add} fold > 3 {add} fold >",
        "{0 gt} filter > {0 gt} filter sum > {0 gt} filter product >",
        "7 {2147483647 inc add add} fold >",
        "9 x# 1 2 {:x@ :x~ inc} map > x~ >",
        "{1 frame :x@ :x~ {inc} map endframe} 'calc' >< 1 2 lt 7 calc? inc! >",
        "{1 frame :x@ :x~ 2 {add} fold endframe} 'calc' >< 1 2 lt 7 calc? inc! >",
        "{1 frame :x@ :x~ row l :x~ inc endframe} 'save' >< "
        "3 row l 1 2 {save} map > row lsum >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    for bad in [
        "{missing} map >", "{missing} filter >", "7 {missing} fold >",
        "1 2 {dup} map >", "1 2 {inc} filter >", "1 2 {inc} fold >",
        "1 2 {0 gt} filter inc >", "1 2 {missing} map >",
        "7 _q# 1 2 {inc} map > _q~ >",
    ]:
        execute(compiler, ("std/line.s. " + bad).encode(), 2)
    for bad in (b"2147483647 {inc} map >", b"2147483647 1 {add} fold >"):
        install(app, execute(compiler, b"std/line.s. " + bad))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    # Eligible operations depend on their own definitions and reachable
    # helpers. Preserve the original executable across unrelated edits.
    mapped = b"std/line.s. 1 2 3 row l row spill {inc} map sum >"
    mapped_image = execute(compiler, mapped)
    for old, new in [
        (b"{map, filter, fold, scan} //", b"{transformations} //\n{new note} //"),
        (b"_map1..?", b" \n  _map1..?  "),
        (b"_filter1..?", b"unknown..?"),
        (b"_pour1..?", b"_pour..?"),
        (b"{_max} fold", b"{_min} fold"),
    ]:
        changed = definitions.replace(old, new, 1)
        assert changed != definitions
        line.write_bytes(changed)
        assert execute(compiler, mapped) == mapped_image
    for old, new in [
        (b"_map1..?", b"_filter1..?"), (b"_map1..?", b"_map..?"),
        (b"_map1$", b"missing$"), (b"_drain1..?", b"absent..?"),
        (b"_spill1..?", b"_spill..?"), (b"_fold1..?", b"unknown..?"),
        (b"{0 {_add} fold}", b"{1 {_add} fold}"), (b"'sum'", b"'other'"),
    ]:
        changed = definitions.replace(old, new, 1)
        assert changed != definitions
        line.write_bytes(changed)
        execute(compiler, mapped, 2)
    line.write_bytes(definitions.replace(b"_map1..?", b"_map..?", 1))
    execute(compiler, b"std/line.s. 1 2 {inc} map >", 2)
    compare_program(b"std/line.s. 1 2 3 row l row spill {1 gt} filter count >")
    line.write_bytes(definitions)
    print("Line declarations, shared helpers, unrelated edits and changed recursion passed")
    print("Line iteration, runtime predicates, nested callbacks, skips and mutations passed")
    signal = (root / "examples/signal-window.s").read_bytes()
    for data in (b"0\n\n", b"2\n-9\n", b"2\n-4 0 2 -7 3\n", b"200\n17 2 4\n"):
        compare_program(signal, data)
    for body in [
        "3 1 4 row l row spill > row spill count > row spill sum > row spill product >",
        "row spill {add} fold > row spill {inc} map > row spill {1 ge} filter product >",
        "3 1 4 row l row spill {inc} map {2 gt} filter sum >",
        "3 1 4 row l row spill {dup 2 gt} filter {sub} fold >",
        "3 1 4 row l row spill {dup {inc} map add} map >",
        "3 1 4 row l row spill {9 lt} filter {1 le} filter count >",
        "3 row l row spill {2147483647 inc add add} fold >",
        "2 3 row l {1 frame :x@ row spill {inc} map sum :x~ add endframe} 'scale' >< "
        "7 scale > 8 scale >",
        "{1 frame :x@ :x~ row l :x~ inc endframe} 'save' >< "
        "3 6 row l row spill {save} map > row lsum >",
        "{1 frame :x@ row l- :x~ endframe} 'erase' >< "
        "2 3 7 row l row spill {erase 2 gt} filter > row lsum >",
        "{2 frame :y@ :x@ row l- :x~ :y~ sub endframe} 'erase' >< "
        "2 3 7 row l row spill {erase} fold > row lsum >",
        "{1 frame :x@ row spill {sub} fold > :x~ endframe} 'emit' >< "
        "1 2 lt 4 emit? inc! > 1 2 row l 1 2 lt 4 emit? inc! >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    energy = (root / "examples/sample-energy.s").read_bytes()
    for data in (b"2\n\n", b"2\n-4 0 2 -7 3\n", b"8\n0 1 -5\n"):
        compare_program(energy, data)
    for body in [
        "3 4 row l row spill row gather row spill >",
        "3 4 row l row spill {inc} map row gather row spill >",
        "3 row l 1 2 3 row gather row lsum > row gather row lsum >",
        "9 x# 1 x~ 3 row gather row spill >",
        "{3 gt} 'large' >< {dup mul large} 'largeSq' >< 1 2 3 {largeSq} filter >",
        "{2 gt} 'large' >< 1 3 4 row l row spill {large} filter dest gather dest spill >",
        "{1 frame :x@ :x~ row l :x~ inc endframe} 'save' >< "
        "3 6 row l row spill {save} map row gather row spill >",
        "2 row spill > 1 2 row l 1 3 row spill {sub} fold >",
        "8 answer# row spill {sub} fold answer# answer~ >",
        "row spill {add} fold count > row spill {sub} fold product >",
        "2 3 5 row l row spill {sub} fold count > row spill {sub} fold product >",
        "1 2 3 row l row spill {sub} fold :value# :value~ inc >",
        "0 row spill {sub} fold inc >",
        "1 2 3 row l 5 row spill {inc} map {sub} fold inc >",
        "1 2 row l 0 row spill {9 gt} filter {add} fold sum >",
        "{1 frame :x@ 0 row spill {add} fold :x~ add endframe} 'calc' >< "
        "19 4 calc add > 2 3 row l 19 4 calc add >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    frames = (root / "examples/line-frames.s").read_bytes()
    for data in (b"0\n\n", b"2\n-1 4 3 0\n", b"-1\n5\n"):
        compare_program(frames, data)
    optional = "std/line.s. {1 frame :arg@ row spill {sub} fold endframe} 'total' >< "
    for consume in (">", "sum >", "product >", "count >", "answer# answer~ >"):
        compare_program((optional + f"3 total {consume} 4 6 row l 9 total {consume}").encode())
    for body in [
        "{1 frame :arg@ row spill endframe} 'items' >< 1 2 3 row l 9 4 items >",
        "{1 frame :arg@ row spill endframe} 'items' >< 3 4 5 row l 22 2 items {sub} fold >",
        "{1 frame :arg@ row spill {3 add} map endframe} 'plus' >< "
        "2 3 row l 3 plus row gather row spill >",
        "{1 frame :arg@ :arg~ row spill endframe} 'seed' >< 2 seed {add} fold inc >",
        "{1 frame :arg@ row spill {1 gt} filter endframe} 'select' >< "
        "2 3 0 4 row l 4 select row gather row spill > 1 row l 7 select count >",
        "{2 frame :x@ :y@ row l- :x~ :y~ add endframe} 'change' >< "
        "4 3 row l 2 row spill {change} fold > row spill >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    consumers = optional + (
        "{2 frame :right@ :left@ :left~ :right~ sub endframe} 'diff' >< "
        "{3 frame :c@ :b@ :a@ :a~ :b~ sub :c~ sub endframe} 'three' >< "
    )
    for chain in ("", "diff ", "three ", "diff diff "):
        for end in (">", "count >", "sum >", "product >", "dest gather dest spill >"):
            expression = f"1 2 3 4 5 total {chain}{end} "
            compare_program((consumers + "9 dest l " + expression + "2 3 row l " + expression
                             + "row l- 5 5 row l " + expression).encode())
    for use in [
        "9 dest l 1 total dest gather dest spill > 5 5 row l 2 total row gather row spill >",
        "8 9 1 total diff row gather row spill > 4 6 row l 8 9 1 total diff row gather row spill >",
        "1 2 3 4 5 total row gather row spill > 5 total row gather row spill >",
    ]:
        compare_program((consumers + use).encode())
    for bad in ("9 1 total diff >", "8 9 1 total three >", "8 9 1 total diff diff >",
                "1 total :dest gather", "1 total diff gather"):
        execute(compiler, (consumers + bad).encode(), 2)
    install(app, execute(compiler, (consumers + "2147483647 -1 1 total diff >").encode()))
    assert execute(app, b"", 2).startswith(b"integer overflow")
    print("Optional gather, source aliases and fixed-arity consumers passed")
    multi = consumers + (
        "{1 frame :x@ :x~ :x~ inc endframe} 'pair' >< "
        "{2 frame :b@ :a@ :a~ :b~ :a~ endframe} 'spread' >< "
    )
    for chain in ("pair", "pair pair", "pair diff", "spread", "spread spread", "spread diff diff"):
        for end in (">", "sum >", "count >", "product >", "dest gather dest spill >"):
            use = f"2 7 1 total {chain} {end} "
            compare_program((multi + use + "8 3 row l " + use + "row l- 4 4 row l " + use).encode())
    compare_program((multi + "2 1 total pair row gather row spill > "
                     "8 3 1 total spread row gather row spill >").encode())
    compare_program((multi + "{1 frame :x@ 99 seen# :x~ 3 endframe} 'change' >< "
                     "7 seen# 8 3 row l seen~ 1 total change > seen~ > "
                     "row l- 2 seen# seen~ 1 total change > seen~ >").encode())
    execute(compiler, (multi + "{1 frame :x@ row l- :x~ 3 endframe} 'erase' >< "
                       "8 3 row l 2 1 total erase >").encode(), 2)
    for bad in ("1 total pair >", "2 1 total spread >", "2 1 total pair three >"):
        execute(compiler, (multi + bad).encode(), 2)
    install(app, execute(compiler, (multi + "2147483647 1 total pair count >").encode()))
    assert execute(app, b"", 2).startswith(b"integer overflow")
    returned = (root / "examples/line-return.s").read_bytes()
    compare_program(returned)
    wrappers = returned.split(b"3 wrap >")[0]
    for end in (b">", b"sum >", b"product >", b"count >", b"dest gather dest spill >",
                b"pair >", b"pair pair sum >"):
        use = b"9 3 wrap " + end + b" "
        compare_program(wrappers + use + b"8 3 row l " + use + b"row l- 4 4 row l " + use)
    compare_program(wrappers + b"7 seen# seen~ 3 wrap row gather row spill > "
                    b"4 wrap > row l- 2 wrap >")
    for invalid in (b"3 wrap", b"3 wrap :bad gather", b"3 wrap inc >"):
        execute(compiler, wrappers + invalid, 2)
    execute(compiler, wrappers.replace(b"2 :v~ samples", b"9 :v~ 0 lt <-? // 2 :v~ samples")
            + b"3 wrap >", 2)
    mixed = (root / "examples/line-exits.s").read_bytes()
    short = mixed.replace(b"7 8 9 :", b"7 8 :")
    long_first = short.replace(b"5 6 :", b"5 6 0 :")
    full = mixed.replace(b"5 6 :", b"5 6 0 :")
    for exits in (short, full, mixed, long_first):
        for end in (b">", b"sum >", b"product >", b"count >", b"dest gather dest spill >"):
            compare_program(exits.replace(b"wrap >", b"wrap " + end))
        compare_program(exits + b"-1 wrap row gather row spill > 0 wrap > 1 wrap >")
    for width in (b"1", b"1 2 3 4"):
        execute(compiler, short.replace(b"5 6 :", width + b" :").replace(b"7 8 :", width + b" :"), 2)
    # Switch widths twice in a single call. A missed guard must not
    # supply either the tail or its presence to the next candidate.
    for exits, third in ((mixed, b"3 4"), (long_first, b"3 4 0")):
        alternating = exits.replace(b"2 :v~ 1 total", third + b" :v~ 2 eq <-! // 2 :v~ 1 total")
        compare_program(alternating + b"2 wrap > 1 wrap > 0 wrap > -1 wrap > 2 wrap >")
    # The next frame owns different slots, even with the same prefix width.
    second = mixed[mixed.index(b"{1 frame"):].replace(b"total", b"subtotal")
    compare_program(long_first + second.replace(b"samples", b"points").replace(b"wrap", b"outer"))
    for wrong in (b"1 :v~ 0 eq <-? //", b"1 2 3 4 :v~ 1 eq <-? //"):
        execute(compiler, mixed.replace(b"2 :v~ 1 total", wrong + b" 2 :v~ 1 total"), 2)
    for wrong in (b":v~ 1 total", b"2 3 :v~ 1 total", b"2 :v~", b"row spill", b"row spill {sub} fold"):
        execute(compiler, mixed.replace(b"2 :v~ 1 total", wrong), 2)
    print("Mixed early widths, optional fallthrough, repeated calls and outer prefixes passed")
    print("Enclosing frame prefixes, present zero, missing tails and aliased gather passed")
    print("Multi-result frame chains, prefix growth, source mutation and optional tails passed")
    unary = optional + "{1 frame :value@ :value~ inc endframe} 'raise' >< "
    for consume in (">", "sum >", "product >", "count >"):
        for call in ("total", "total raise", "total raise raise"):
            compare_program((unary + f"8 9 3 {call} {consume} 4 6 row l 5 7 4 {call} {consume} "
                             f"row l- 5 5 row l 2 3 {call} {consume} row l- 7 1 {call} {consume}").encode())
    compare_program((optional.replace("row spill", "99 seen# row spill")
                     + "7 seen# seen~ 3 total > seen~ >").encode())
    early = "std/line.s. {1 frame :x@ 99 :x~ 0 lt <-? // 88 :x~ 0 eq <-? // "
    compare_program((early + "row spill {sub} fold endframe} 'fallback' >< "
                     "1 fallback > 0 fallback > 3 1 fallback > 4 6 row l 8 5 fallback > -4 fallback >").encode())
    compare_program((optional + "{1 frame :x@ 7 :x~ 0 lt <-? // :x~ total endframe} 'maybe' >< "
                     "1 maybe > -1 maybe > 5 5 row l 2 maybe > -3 maybe >").encode())
    for bad in [
        early.replace("99", "99 2").replace("88", "88 3") + "row spill {sub} fold endframe} 'bad' >< 1 bad >",
        unary + "1 total raise >", unary + "2 1 total raise", unary + "2 1 total inc >",
        optional + "{1 frame :x@ :x~ :x~ endframe} 'pair' >< 1 total pair >",
        optional + "{2 frame :x@ :y@ :x~ :y~ add endframe} 'both' >< 2 1 total both >",
    ]:
        execute(compiler, bad.encode(), 2)
    for overflow in ["2147483647 1 1 total sum >", "2147483647 1 total raise >",
                     "1 row l 1 -2147483648 -1 1 total product >", "2147483647 row l 0 1 total raise >"]:
        install(app, execute(compiler, (unary + overflow).encode()))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    for bad in ("1 total inc >", "1 total 2 add >", "1 total"):
        execute(compiler, (optional + bad).encode(), 2)
    print("Gather, aliases, named predicates, seeded folds and variable frame results passed")
    for bad in ("spill >", "row spill {bad} map >", "row spill {sub} fold inc >",
                "0 row spill {1 gt} filter {sub} fold inc >", "row spill :dest gather",
                "row spill 5 gather", "1 2 gather", "row spill missing gatherMore",
                "{unknown} 'pred' >< row spill {pred} filter >",
                "row spill {inc} filter >", "row spill {dup} fold >",
                "row spill {dup} map >", "row spill {inc} map {missing} fold >"):
        execute(compiler, ("std/line.s. " + bad).encode(), 2)
    install(app, execute(compiler, signal))
    assert execute(app, b"1\n46341\n", 2) == b"integer overflow or invalid divisor\n"
    pipeline = b"std/line.s. row byte_stdin row spill {1 gt} filter {inc} map sum >"
    install(app, execute(compiler, pipeline))
    assert int(execute(app, bytes(range(4)) * 131072)) == 7 * 131072
    # A miss before the first hit cannot establish callback bindings.
    # A miss after it must preserve the total in the register loop.
    byte_load = bytes.fromhex("47 0f b6 94 04 00 00 00 00")
    word_load = bytes.fromhex("47 8b 94 84 00 00 00 00")
    assert byte_load in app.read_bytes()
    for op in ("gt", "ge", "lt", "le", "eq"):
        filtered = f"std/line.s. 0 1 2 0 3 2 1 2 row l row spill {{2 {op}}} filter {{inc}} map sum >"
        compare_program(filtered.encode())
    # A slot threshold, item, index, bound, destination and total fit
    # in six registers. Verify a miss on either side of the first hit.
    slot_filter = pipeline.replace(b"row spill {1 gt}", b"1 cutoff# row spill {cutoff~ gt}")
    install(app, execute(compiler, slot_filter))
    assert int(execute(app, bytes(range(4)) * 131072)) == 7 * 131072
    assert byte_load in app.read_bytes()
    # Only the accumulation can overflow in the hot byte loop.
    # A numeric writer anywhere in the program invalidates that proof.
    checked_add = bytes.fromhex("01 f7 0f 80")  # add edi,esi / jo
    checked_inc = bytes.fromhex("01 c8 0f 80")
    def hot_loop(image):
        start = image.index(byte_load if byte_load in image else word_load)
        return image[start:image.index(bytes.fromhex("45 39 c8"), start)]

    # A seed survives an empty input. A nonempty callback still
    # runs in order, including any work after the arithmetic.
    for op, instruction in (("sub", "45 29 d3"), ("add", "45 01 d3")):
        seeded = f"std/line.s. row byte_stdin 7 row spill {{{op}}} fold >".encode()
        for data in (b"", b"\x05", b"\xff\x00\x02\x07"):
            # byte_stdin belongs to the freestanding profile. Feed
            # the same items to the interpreter as a numeric list.
            values = " ".join(map(str, data)) + " row l" if data else ""
            compare_program(seeded.replace(b"row byte_stdin", values.encode()))
            expected = execute(app, b"")
            install(app, execute(compiler, seeded))
            assert execute(app, data) == expected
        loop = hot_loop(app.read_bytes())
        assert loop.startswith(byte_load + bytes.fromhex(instruction + " 0f 80"))
        # Packed inputs take the SSE2 path only with enough headroom.
        # There is still a scalar checked update and a final result copy.
        byte_sums = bytes.fromhex("66 0f f6 c8")
        assert loop.count(bytes.fromhex(instruction + " 0f 80")) == 1
        assert byte_sums in loop
        copied = bytes.fromhex("44 89 de")
        assert copied not in loop
        assert copied in app.read_bytes().split(loop, 1)[1][:16]
        sign = 1 if op == "add" else -1
        for length in range(51):
            data = bytes((211 + i * 73) % 256 for i in range(length))
            assert int(execute(app, data)) == 7 + sign * sum(data)
        full = b"\xff" * 524288
        assert int(execute(app, full)) == 7 + sign * sum(full)
        other_bank = seeded.replace(b"row byte_stdin", b"7 prev l row byte_stdin")
        install(app, execute(compiler, other_bank))
        assert byte_sums in app.read_bytes()
        assert int(execute(app, bytes(range(256)))) == 7 + sign * sum(range(256))
        # Signed cells retain an overflow branch for each of four
        # updates plus the scalar tail. They cannot use unsigned sums.
        wide = seeded.replace(b"row byte_stdin", b"9 other l 3 -4 0 -1 8 3 19 -22 0 17 row l")
        compare_program(wide)
        assert app.read_bytes().count(bytes.fromhex(instruction + " 0f 80")) == 5
        assert byte_sums not in app.read_bytes()
        bound = -2147483648 if op == "sub" else 2147483647
        edge = seeded.replace(b"7 row", f"{bound} row".encode())
        install(app, execute(compiler, edge))
        assert int(execute(app, b"\0\0")) == bound
        for at in (0, 1, 2, 3, 4, 15, 16, 17, 31, 32, 48):
            data = bytes(at) + b"\x01" + bytes(48 - at)
            assert execute(app, data, 2) == b"integer overflow or invalid divisor\n"
        for margin in (0, 1):
            # At the exact headroom boundary the vector sum fits.
            # One step closer to the endpoint forces the scalar path.
            start = bound - sign * (sum(full) - margin)
            near = seeded.replace(b"7 row", f"{start} row".encode())
            install(app, execute(compiler, near))
            if margin:
                assert execute(app, full, 2) == b"integer overflow or invalid divisor\n"
            else:
                assert int(execute(app, full)) == bound
        # The final mathematical sum would fit. Checked native i32
        # arithmetic must fail on the second step before cancellation.
        cancel = edge.replace(b"row byte_stdin", b"0 1 -1 0 0 0 row l")
        install(app, execute(compiler, cancel))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    # The scalar first hit initializes all the live slots. Later
    # groups use an unsigned byte mask, then finish on a scalar item.
    for op in ("gt", "ge", "lt", "le", "eq"):
        predicate = getattr(operator, op)
        for cutoff in ("127", "cutoff~"):
            direct_sum = (f"std/line.s. 127 cutoff# row byte_stdin row spill "
                          f"{{{cutoff} {op}}} filter sum > cutoff~ >").encode()
            install(app, execute(compiler, direct_sum))
            assert byte_sums in app.read_bytes()
            for size in (0, 1, 15, 16, 17, 18, 31, 32, 33, 34, 49, 50, 256, 521):
                pattern = b"\x7f\x80\x00\xff\xfe\x7e" if size < 51 else bytes(range(256))
                data = (pattern * 9)[:size]
                expected = sum(x for x in data if predicate(x, 127))
                assert execute(app, data).split() == [str(expected).encode(), b"127"]
            for data in (bytes(512), b"\xff" * 512, b"\x7f" * 512, bytes(500) + b"\xff"):
                assert int(execute(app, data).split()[0]) == sum(x for x in data if predicate(x, 127))
            compare_program(direct_sum.replace(b"row byte_stdin", b"0 1 126 127 128 254 255 row l"))
            assert byte_sums not in app.read_bytes()
    for bound in (-2147483648, -1, 0, 1, 127, 254, 255, 256, 2147483647):
        raw = (f"std/line.s. {bound} cutoff# 1 spare l row byte_stdin "
               "row spill {cutoff~ gt} filter sum >").encode()
        install(app, execute(compiler, raw))
        data = bytes(range(256)) * 2048
        assert int(execute(app, data)) == sum(x for x in range(256) if x > bound) * 2048
    late = b"std/line.s. row byte_stdin row spill {late~ gt} filter sum > 8 late#"
    install(app, execute(compiler, late))
    assert int(execute(app, b"")) == 0
    assert execute(app, b"\x01" * 128, 2) == b"uninitialized binding\n"
    # A mapped group needs both the sum of the bytes and the number
    # selected. Include exact group boundaries and a final scalar miss.
    assert byte_sums in execute(compiler, slot_filter)
    for op in ("gt", "ge", "lt", "le", "eq"):
        predicate = getattr(operator, op)
        for threshold in ("127", "cutoff~"):
            for body, factor, bias in (("inc", 1, 1), ("dec", 1, -1), ("3 mul", 3, 0),
                                       ("2 mul inc", 2, 1), ("8 mul -128 sub", 8, 128),
                                       ("4 mul -128 add", 4, -128)):
                raw = (f"std/line.s. 127 cutoff# 3 spare l row byte_stdin row spill "
                       f"{{{threshold} {op}}} filter {{{body}}} map sum > cutoff~ >").encode()
                install(app, execute(compiler, raw))
                assert bytes.fromhex("66 0f d7 cc") in hot_loop(app.read_bytes())
                for size in (0, 1, 16, 17, 18, 33, 34, 67, 513):
                    data = ((b"\x7f\x80\xff\x00\x01\x7e" * 12) + bytes(range(256)) * 2)[:size]
                    expected = sum(factor*x + bias for x in data if predicate(x, 127))
                    assert execute(app, data).split() == [str(expected).encode(), b"127"]
    for body in (b"9 mul", b"128 add", b"inc inc", b"dup mul", b"2 mul 2 mul", b"2 mod"):
        assert byte_sums not in execute(compiler, slot_filter.replace(b"{inc}", b"{" + body + b"}"))
    for bound in (-1, 256):
        raw = slot_filter.replace(b"1 cutoff#", f"{bound} cutoff#".encode())
        install(app, execute(compiler, raw))
        assert int(execute(app, full)) == (256*len(full) if bound < 0 else 0)
    print("Filtered byte maps, signed offsets, bounds, named cutoffs and packed sums passed")
    # The seed is outside the predicate. A zero byte can be a hit.
    # Exercise both the duplicated and the named byte across the join.
    def filtered_fold(op, threshold, relation, named=False, seed=7):
        body = (f"item@ item~ {threshold} {relation} {{item~ {op}}} {{}}" if named else
                f"dup {threshold} {relation} {{{op}}} {{drop}}")
        return (f"std/line.s. 127 cutoff# row byte_stdin {seed} row spill "
                f"{{{body} if}} fold >").encode()

    for op, sign, limit in (("add", 1, 2147483647), ("sub", -1, -2147483648)):
        for relation in ("gt", "ge", "lt", "le", "eq"):
            predicate = getattr(operator, relation)
            for named in (False, True):
                raw = filtered_fold(op, "cutoff~" if named else "127", relation, named)
                sample = b"\x00\x80\x7f\xff" * 9
                values = " ".join(map(str, sample)) + " row l"
                compare_program(raw.replace(b"row byte_stdin", values.encode()))
                assert byte_sums not in app.read_bytes()
                expected = execute(app, b"")
                install(app, execute(compiler, raw))
                assert byte_sums in app.read_bytes()
                assert execute(app, sample) == expected
                for size in (0, 1, 16, 17, 18, 33, 34, 65, 513):
                    data = (bytes(range(256)) * 3)[:size]
                    total = 7 + sign * sum(x for x in data if predicate(x, 127))
                    assert int(execute(app, data)) == total
        edge = filtered_fold(op, "cutoff~", "gt", seed=limit)
        install(app, execute(compiler, edge))
        assert byte_sums in app.read_bytes()
        assert int(execute(app, bytes(65))) == limit
        for at in (0, 1, 15, 16, 17, 32, 63, 64):
            data = bytes(at) + b"\xff" + bytes(64-at)
            assert execute(app, data, 2) == b"integer overflow or invalid divisor\n"
        for margin in (0, 1):
            start = limit - sign * (255 * len(full) - margin)
            install(app, execute(compiler, filtered_fold(op, "127", "gt", seed=start)))
            data = b"\0" + full[1:]
            assert int(execute(app, data)) == start + sign * 255 * (len(full)-1)
            if margin:
                assert execute(app, full, 2) == b"integer overflow or invalid divisor\n"
            else:
                assert int(execute(app, full)) == limit
    conditional = filtered_fold("sub", "cutoff~", "gt")
    for cutoff in (-1, 256):
        install(app, execute(compiler, conditional.replace(b"127 cutoff#", f"{cutoff} cutoff#".encode())))
        assert int(execute(app, full)) == (7 - 255 * len(full) if cutoff < 0 else 7)
    mixed = conditional.replace(b"127 cutoff#", b"127 cutoff# 255 cutoff@")
    install(app, execute(compiler, mixed))
    assert byte_sums not in app.read_bytes() and int(execute(app, full)) == 7
    assert byte_sums not in execute(compiler, conditional.replace(b"{sub}", b"{mul}"))
    late = conditional.replace(b"127 cutoff# ", b"") + b" 127 cutoff#"
    install(app, execute(compiler, late))
    assert int(execute(app, b"")) == 7
    assert execute(app, full, 2) == b"uninitialized binding\n"
    print("Conditional byte folds, checked seeds, empty selections and scalar fallbacks passed")
    print("Packed filtered sums, signed cutoffs, all five comparisons and scalar fallbacks passed")
    simple = b"std/line.s. row byte_stdin row spill sum >"
    install(app, execute(compiler, simple))
    assert byte_sums in app.read_bytes()
    assert int(execute(app, full)) == sum(full)
    mapped = simple.replace(b"spill sum", b"spill {inc} map sum")
    assert byte_sums not in execute(compiler, mapped)
    for body in ("-2147483648 row l -1 row spill {sub} fold >",
                 "3 7 9 row l 11 row spill {sub 2 add} fold >",
                 "5 2 1 row l 7 row spill {sub} fold > 9 row spill {add} fold >"):
        compare_program(("std/line.s. " + body).encode())
    print("Seeded register arithmetic, empty inputs and first checked failures passed")
    install(app, execute(compiler, slot_filter))
    loop = hot_loop(app.read_bytes())
    assert loop.count(checked_add) == 1 and checked_inc not in loop
    assert bytes.fromhex("45 39 da") in loop  # cmp r10d,r11d
    assert loop.count(bytes.fromhex("41 ff c0")) == 1  # one shared increment of r8d
    for write in (b"2147483647 row l", b"2147483647 row 1 l=",
                  b"1 at# 2147483647 row at~ l="):
        mutated = slot_filter.replace(b"1 cutoff#", write + b" 1 cutoff#")
        install(app, execute(compiler, mutated))
        loop = hot_loop(app.read_bytes())
        assert loop.startswith(word_load) and checked_inc in loop and checked_add in loop
        assert execute(app, b"\x02\x03", 2).startswith(b"integer overflow")
    for setup in (b"7 row l row byte_stdin", b"row byte_stdin row l- 2 2147483647 row l",
                  b"row byte_stdin input <_ {~input~} row /l"):
        image = execute(compiler, slot_filter.replace(b"row byte_stdin", setup))
        loop = hot_loop(image)
        assert loop.startswith(word_load) and checked_inc in loop and checked_add in loop
    # An overflowing literal addition or subtraction still needs its
    # lower or upper endpoint checked on the second iteration.
    checked_count = pipeline.replace(b"1 gt", b"0 ge").replace(b"sum", b"count")
    for operation in (b"2147483646 add", b"-2147483646 sub", b"neg 2147483647 sub"):
        install(app, execute(compiler, checked_count.replace(b"inc", operation)))
        assert execute(app, b"\x00\x02", 2).startswith(b"integer overflow")
    print("Measured byte ranges, indexed writes, split rows and checked sums passed")
    for op in ("gt", "ge", "lt", "le", "eq"):
        for callback in ("inc", "dec", "neg"):
            compare_program(f"std/line.s. 2 cutoff# 0 1 2 0 3 2 1 2 row l row spill "
                            f"{{cutoff~ {op}}} filter {{{callback}}} map sum > cutoff~ >".encode())
    lazy = b"std/line.s. row byte_stdin row spill {2 gt} filter {late~ add} map sum > 8 late#"
    install(app, execute(compiler, lazy))
    assert execute(app, bytes([1, 0, 2])) == b"\n 0"
    assert execute(app, bytes([1, 0, 2, 4]), 2) == b"uninitialized binding\n"
    print("Runtime spill chains, fold order, source snapshots and 524288 inputs passed")
    # Use all 32 list slots. A second list for the transform would
    # exceed the limit. Check both paths with the same interpreter.
    occupied = " ".join(f"bank{i} l-" for i in range(31))
    # Materializing the filter or taking an unnecessary source snapshot
    # would require a 33rd list. Exercise inline and declared operations.
    scale = "{1 frame :x@ :x~ 2 mul endframe} 'scale' >< "
    for callback in ("inc dec", "dup mul", "2 mul inc", "scale", "scale inc", "scale scale"):
        for consumer in ("sum", "product", "count"):
            compare_program((f"std/line.s. {scale}{occupied} 1 cutoff# 1 4 0 3 row l "
                             f"row spill {{cutoff~ gt}} filter {{{callback}}} map {consumer} >").encode())

    # Keep the declaration in both sources, so byte equality also
    # checks the loop's register layout, transfers and call removal.
    inline_source = (b"std/line.s. {1 frame :v@ :v~ 2 mul endframe} 'scale' >< "
                     b"127 cutoff# row byte_stdin row spill {cutoff~ gt} filter {scale inc} map sum >")
    for body in (b"2 mul", b"3 add", b"2 sub", b"7 mod", b"2 mul inc",
                 b"2 mul inc 7 mod 3 sub 2 mul", b"inc dec 2 mul 5 add"):
        named = inline_source.replace(b"2 mul", body)
        direct = named.replace(b"scale inc", body + b" inc")
        assert execute(compiler, named) == execute(compiler, direct)
    chain = inline_source.replace(b"2 mul", b"2 mul inc").replace(b"scale inc", b"scale")
    assert execute(compiler, chain) == execute(compiler, chain.replace(b"{scale}", b"{2 mul inc}"))
    for body in (b"2 mul inc", b":v~ mul inc", b"2 mul :v~ add", b"2 mul inc 7 mod"):
        test = chain.replace(b"2 mul inc", body).replace(b"row byte_stdin", b"128 1 129 row l")
        compare_program(test)
    data = bytes(range(256))
    for factor, sib in ((2, 0x45), (4, 0x85), (8, 0xC5)):
        for offset, op in ((1, "add"), (-128, "add"), (127, "sub"), (-128, "sub")):
            expr = f"{factor} mul {offset} {op}".encode()
            scaled = execute(compiler, chain.replace(b"2 mul inc", expr))
            bias = offset if op == "add" else -offset
            # REX.X selects r10 as index, the destination is esi.
            lea = bytes([0x42, 0x8D, 0x34, sib | 0x10]) + bias.to_bytes(4, "little", signed=True)
            assert lea in hot_loop(scaled) and hot_loop(scaled).count(checked_add) == 1
            install(app, scaled)
            assert int(execute(app, data)) == sum(factor*x + bias for x in data if x > 127)
    for expr in (b"3 mul inc", b"2 mul 128 add", b"4 mul -129 sub"):
        fallback = execute(compiler, chain.replace(b"2 mul inc", expr))
        assert bytes.fromhex("0f af c1") in hot_loop(fallback)
    unbounded = chain.replace(b"row byte_stdin", b"row byte_stdin 2147483647 row l")
    install(app, execute(compiler, unbounded))
    assert bytes.fromhex("0f af c1 0f 80") in hot_loop(app.read_bytes())
    assert execute(app, bytes([128]), 2).startswith(b"integer overflow")
    print("Scaled byte offsets, signed boundaries and unbounded list fallbacks passed")
    # Later operations cannot mask an earlier checked failure.
    for body in (b"2147483647 mul 0 mul", b"2 mul 0 mod inc", b"2147483647 add dec"):
        install(app, execute(compiler, chain.replace(b"2 mul inc", body)))
        assert execute(app, bytes([0, 127])) == b"\n 0"
        assert execute(app, bytes([0, 128]), 2).startswith(b"integer overflow")
    image = execute(compiler, inline_source)
    checked_product = bytes.fromhex("0f af c1 0f 80")
    assert checked_product not in hot_loop(image)
    assert hot_loop(image).count(checked_add) == 1
    install(app, image)
    assert int(execute(app, bytes(range(256)))) == sum(2*x + 1 for x in range(128, 256))
    for body in (b":v~ mul", b"2147483647 mul"):
        overflowing = inline_source.replace(b"2 mul", body)
        if body == b":v~ mul":
            overflowing = overflowing.replace(b"row byte_stdin", b"row byte_stdin 46341 row l")
        install(app, execute(compiler, overflowing))
        assert checked_product in hot_loop(app.read_bytes())
        assert execute(app, bytes([128, 255]), 2).startswith(b"integer overflow")
    # A side effect requires its original frame. The final binding
    # is visible even when a later item misses the filter.
    compare_program(inline_source.replace(b"row byte_stdin", b"135 137 1 row l")
                    .replace(b":v~ 2 mul", b":v~ seen# :v~ 2 mul") + b" seen~ >")
    print("Arithmetic frame inlining, exact hot loops and checked product bounds passed")

    # A write inside a frame can affect a later comparison. Reuse the
    # already lowered map after completing the filter in a separate loop.
    for change in ("9 cutoff#", "9 cutoff@", "9 row 1 l=", ":x~ >"):
        action = "{1 frame :x@ " + change + " :x~ endframe} 'act' >< "
        for end in ("sum > row spill >", "row gather row spill >"):
            compare_program(("std/line.s. " + action + "1 2 3 row l 0 cutoff# row spill "
                             "{cutoff~ gt} filter {act inc} map " + end + " cutoff~ >").encode())
    compare_program(b"std/line.s. 1 2 3 row l 0 cutoff# row spill {cutoff~ gt} filter "
                    b"{dup 9 cutoff@ add} map {2 gt} filter sum > cutoff~ >")
    print("Compound maps, numeric frame effects, snapshots and threshold writes passed")
    for init in ("row l-", "1 row l", "-4 2 0 3 11 row l"):
        compare_program(f"std/line.s. {occupied} {init} 7 row spill {{sub}} fold >".encode())
        compare_program(f"std/line.s. {occupied} {init} 2 cutoff# row spill "
                        "{cutoff~ gt} filter {inc} map sum >".encode())
        for transform in ("{inc} map", "{dup mul} map", "{2 gt} filter", "{4 le} filter",
                          "{0 gt} filter {inc} map", "{2 le} filter {dup mul} map"):
            for consumer in ("sum", "product", "count"):
                compare_program(f"std/line.s. {occupied} {init} row spill "
                                f"{transform} {consumer} >".encode())
    for body in [
        "7 1 10 row l row spill {6 gt} filter {inc} map row gather row spill >",
        "2 0 -1 4 row l row spill {0 gt} filter {dup mul} map {9 gt} filter >",
        "1 2 row l row spill {3 gt} filter {2147483647 add} map product >",
        "2 3 5 row l row spill {1 gt} filter {dup {inc} map add} map sum >",
        "{1 frame :x@ :x~ row 1 l= :x~ endframe} 'touch' >< "
        "3 6 4 row l row spill {3 gt} filter {touch} map sum > row spill >",
        "{1 frame :x@ :x~ > :x~ endframe} 'tap' >< "
        "2 3 row l row spill {2 gt} filter {tap} map sum >",
        "1 2 3 row l 5 value# row spill {1 gt} filter {dup value@ inc} map sum > value~ >",
        "0 cutoff# 1 cutoff@ 1 2 3 row l row spill {cutoff~ gt} filter {inc} map sum > cutoff~ >",
        "0 cutoff# 1 2 3 row l row spill {cutoff~ gt} filter {abs} map sum >",
        "0 cutoff# 1 2 3 row l row spill {cutoff~ gt} filter {inc dec} map sum >",
        # A map write must not change the preceding filter's threshold.
        "1 2 3 row l 0 value# row spill {value~ gt} filter {dup 9 value@ add} map sum > value~ >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    for body, error in [
        ("1 2147483647 row l 0 cutoff# row spill {cutoff~ gt} filter {inc} map count >",
         b"integer overflow"),
        ("1 2147483647 row l row spill {0 gt} filter {inc} map count >", b"integer overflow"),
        ("1 2147483647 row l row spill {inc 0 gt} filter {late~ add} map sum > 7 late#", b"integer overflow"),
        ("2147483647 1 0 row l row spill {-1 gt} filter {dup 0 eq {late~ add} when} map sum > 7 late#",
         b"uninitialized binding"),
    ]:
        install(app, execute(compiler, ("std/line.s. " + body).encode()))
        assert execute(app, b"", 2).startswith(error)
    print("Filtered maps, full list banks, snapshots and failure precedence passed")
    fused = execute(compiler, b"std/line.s. row byte_stdin row spill {inc} map sum >")
    # The indexed register load reads the original list at displacement zero.
    assert byte_load in fused
    install(app, fused)
    assert int(execute(app, bytes(range(256)) * 2048)) == 128 * 257 * 2048
    square = execute(compiler, b"std/line.s. row byte_stdin row spill {dup mul} map sum >")
    assert byte_load in square
    install(app, square)
    data = bytes(range(256)) * 64
    assert int(execute(app, data)) == sum(x * x for x in data)
    for body in ["1 2 3 row l row spill {} map sum >",
                 "1 2 3 row l row spill {drop 4} map product >",
                 "1 2 3 row l row spill {dup mul} map {1 gt} filter sum >"]:
        compare_program(("std/line.s. " + body).encode())
    # Count still evaluates every callback. A later error cannot
    # disappear when the earlier numeric results are discarded.
    for body in ("1 2147483647 row l row spill {inc} map count >",
                 "2147483647 1 row l row spill {0 gt} filter sum >",
                 "1 0 row l row spill {3 swap mod} map count >"):
        install(app, execute(compiler, ("std/line.s. " + body).encode()))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    for body in [
        "{1 frame :x@ row l- :x~ endframe} 'erase' >< "
        "2 3 7 row l row spill {erase 2 gt} filter sum > row lsum >",
        "1 -2 3 row l row spill {dup 0 lt {neg} when} map product >",
        "3 1 4 row l row spill {dup {inc} map add} map sum >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    # A later callback failure takes precedence over overflow of
    # the earlier sum. These branches must retain their second pass.
    for transform in ("{dup 0 eq {late~ add} when} map",
                      "{dup 0 eq {late~ add} when 0 ge} filter"):
        body = f"std/line.s. 2147483647 1 0 row l row spill {transform} sum > 7 late#"
        install(app, execute(compiler, body.encode()))
        assert execute(app, b"", 2) == b"uninitialized binding\n"
    for body in [
        "{1 frame :x@ :x~ > :x~ endframe} 'tap' >< 2 3 row l row spill {tap} map sum >",
        "{1 frame :x@ :x~ row 1 l= :x~ endframe} 'touch' >< "
        "3 6 row l row spill {touch} map sum > row spill >",
        "1 2 3 row l 4 value# row spill {value~ add dup value@} map sum > value~ >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    mixed = b"std/line.s. 1 2 3 row l 5 value# row spill {dup value@ inc} map sum > value~ >"
    assert bytes.fromhex("45 39 c8 0f") not in execute(compiler, mixed)
    compare_program(mixed)
    print("Single-pass maps and filters, capacity, errors and effectful fallbacks passed")
    for sample in (b"2 3 7\n", b"-4 -3 -8\n", b"-5 0 8 8\n", b"7\n"):
        compare_program(stats, sample)
    for body in [
        "row lsum > row lproduct > row lmin > row lmax >",
        "1 2 row l row lsum row lproduct add >",
        "1 2 row l row lsum > 5 row 0 l= row lsum > row l- row lsum >",
        "2 3 row l {1 frame :x@ :x~ row lsum add endframe} 'scale' >< 7 scale >",
        "-2147483648 2147483647 row l row lmin > row lmax > row lsum >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    for word in ("lsum", "lproduct", "lmin", "lmax"):
        for init in ("row l-", "1 row l", "2 3 row l"):
            compare_program(f"std/line.s. {init} {{1 frame :x@ row {word} endframe}} "
                            f"'calc' >< 1 2 lt 7 calc? inc! >".encode())
    # Each fold has its own captured length and register path.
    # Check changed lengths, two array bases and the second pass.
    indexed_load = bytes.fromhex("47 8b 94 84")
    # Four scalar paths use displacement zero. The grouped sum
    # also reads the four adjacent cells at offsets 0, 4, 8 and 12.
    stats_image = execute(compiler, stats)
    offsets = [stats_image.count(indexed_load + n.to_bytes(4, "little"))
               for n in range(0, 16, 4)]
    assert offsets == [5, 1, 1, 1], offsets
    for body in [
        "7 4 5 row l 2 4 -3 other l row lmin other lmax > row lsum other lproduct >",
        "-7 -4 -5 row l row lmax > row l- 2 6 row l row lmin >",
        "0 -2147483648 2147483647 row l row lmin row lmax >",
        "1 4 9 row l 3 row 0 l= row lsum > 6 row l row lproduct >",
    ]:
        compare_program(("std/line.s. " + body).encode())
    # A callback that changes the length cannot use the measured path.
    moving = b"std/line.s. { i~ stop~ == <-? // row i~ x [l] x~ > 4 row l i; loop.. } loop$ 2 row l 0 i# 3 stop# loop."
    assert indexed_load not in execute(compiler, moving)
    compare_program(moving)
    for terms in [b"2147483647 1 row l row lsum >", b"46341 46341 row l row lproduct >"]:
        install(app, execute(compiler, b"std/line.s. " + terms))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"
    compare_program(b"std/line.s. 2 3 row l {1 frame :x@ :x~ abs row lsum add endframe} "
                    b"'calc' >< 1 2 lt 7 calc? inc! >")
    install(app, execute(compiler, b"std/line.s. row byte_stdin row lsum >"))
    assert int(execute(app, bytes([1]) * 524288)) == 524288
    assert execute(app, bytes([1]) * 524289, 2) == b"list capacity exceeded\n"
    # The source determines both the arithmetic and the initial value.
    fold = b"std/line.s. 3 5 row l row lsum >"
    for old, new in [(b"n~ _litem", b"0 _litem"), (b"_lsum \\&&&", b"missing \\&&&"),
                     (b"\\+ =~ _lacc#", b"\\+ =~ wrong#"), (b"\\[l]", b"\\l=")]:
        changed = definitions.replace(old, new)
        assert changed != definitions
        line.write_bytes(changed)
        execute(compiler, fold, 2)
    line.write_bytes(definitions.replace(b"\\+ =~ _lacc#", b"\\* =~ _lacc#")
                     .replace(b"0 _lacc#", b"2 _lacc#"))
    install(app, execute(compiler, fold))
    line.unlink()
    assert int(execute(app, b"")) == 30
    print("Source list folds, guard effects, empty lists, overflow and altered helpers passed")

    library_math = (root / "core/std/math.s").read_bytes()
    distance = (root / "examples/bounded-distance.s").read_bytes()
    execute(compiler, distance, 2)
    math.write_bytes(library_math)
    for body in [
        "7 3 sq add >", "4 9 2 lerp >", "2 4 9 2 lerp mul >",
        "-9 floor > 7 ceil > -3 frac >",
        "-5 trunc > 0 trunc > 9 trunc >",
        "2 8 lt 5 sq? inc! > 2 1 lt 5 sq? inc! >",
        "2 1 gt 4 floor? ceil! > 7 0 lt 4 neg? sq! >",
        "4 2 lt 5 sq! > 8 0 1 gt 46341 sq? add >",
        "{dup mul} 'square' >< {square inc} 'up' >< 4 1 0 gt up? dec! >",
        "{1 frame :x@ :x~ 0 gt :x~ sq? neg! endframe} 'choose' >< -5 choose > 7 choose >",
        "{dup} 'twice' >< {inc dup} 'neighbors' >< 1 0 gt 7 twice? neighbors! >",
        "1 2 lt 9 5 sq? inc! sub >",
        "0 sign > -9 sign > 8 sign >",
        "1 2 lt 3 sign? inc! >", "1 2 lt -3 sign? inc! >", "1 2 gt -3 sign? inc! >",
        "17 1 2 lt 3 sign? inc! add >",
        "7 2 4 clamp > -7 2 4 clamp > 3 2 4 clamp >",
        "{1 frame :x@ :x~ sq endframe} 'square' >< 9 square >",
    ]:
        compare_program(("std/math.s. " + body).encode())
    for data in [b"-3\n4\n", b"0\n0\n", b"123\n-45\n", b"-2147483648\n2147483647\n"]:
        compare_program(distance, data)
    for body in ["1 2 lt 3 sq? dup! >", "1 2 lt 3 sign? dup! >",
                 "{missing} 'bad' >< 2 1 lt 7 bad? inc! >",
                 "{dup mul} 'square' >< 2 1 lt square? inc! >",
                 "2 sqrt >", "5 gcd >", "9 round >", "5 1 lerp >", "2 4 hypotenuse >"]:
        execute(compiler, ("std/math.s. " + body).encode(), 2)
    execute(compiler, b"std/core.s. 2 sq >", 2)
    install(app, execute(compiler, b"std/math.s. 46341 sq >"))
    execute(app, b"", 2)
    square = b"std/math.s. 5 sq >"
    for incompatible in [library_math + b"\n1 >", library_math.replace(b"dup mul", b"dup missing"),
                         library_math.replace(b"std/line.s.", b"unknown.s."),
                         library_math.replace(b"dup mul", b"sq"), b"\xff"]:
        math.write_bytes(incompatible)
        execute(compiler, square, 2)
    math.write_bytes(library_math.replace(b"dup mul", b"dup add"))
    install(app, execute(compiler, square))
    math.unlink()
    assert int(execute(app, b"")) == 10
    print("Source math, compound words, unsupported bodies and source removal passed")

    # One argument with a single dot is a repeat count in Slang.
    # Use the pass form for unary calls. Pops bind right to left.
    core = "std/core.s. "
    for body in [
        "-4 0 lt -4 neg? >",
        "5 0 lt 5 neg? >",
        "7 3 lt 7 3 drop? nip! >",
        "8 0 gt 4 9 swap? sub >",
        "{1 frame :x@ :x~ 2 mul endframe} 'twice' >< 5 0 gt 7 twice? >",
        "{1 frame :x@ :x~ 2 mul endframe} 'twice' >< 5 0 gt 7 twice? inc! >",
        "1 2 le 3 4 add? sub! >",
        "2 2 ge 7 1 sub? add! >",
        "1 0 eq 7 inc? dec! >",
        "7 3 4 lt 0 6 swap? sub add >",
        "4 dup 0 lt neg? >",
        "7 0 lt 3 inc! >",
        "2 1 lt 2147483647 inc? dec! >",
        "{1 frame :x@ :x~ 0 lt :x~ neg? endframe} 'distance' >< -7 distance > 5 distance >",
        "{1 frame :x@ :x~ abs endframe} 'dist' >< 5 0 gt 7 dist? inc! >",
        "{1 frame :x@ :x~ abs endframe} 'dist' >< 5 0 gt -7 dist? inc! >",
        "{1 frame :x@ :x~ abs endframe} 'dist' >< 5 0 lt -7 dist? inc! >",
        "{1 frame :x@ :x~ abs endframe} 'dist' >< 99 5 0 gt 7 dist? inc! add >",
        "{1 frame :x@ :x~ abs endframe} 'dist' >< {1 frame :x@ :x~ dist endframe} 'wrap' >< 5 0 gt 7 wrap? inc! >",
        "{1 frame :x@ :x~ abs endframe} 'dist' >< 5 0 gt 7 dist? dist! >",
        "{1 frame :x@ :x~ :x~ 0 lt <-? // :x~ inc endframe} 'adjust' >< -3 adjust > 3 adjust >",
        "{1 frame :x@ :x~ :x~ 0 lt <-! // :x~ neg endframe} 'adjust' >< -3 adjust > 3 adjust >",
        "{1 frame :x@ :x~ :x~ 0 lt <-? // :x~ inc endframe} 'adjust' >< 1 2 lt 3 adjust? inc! >",
        "{1 frame :x@ :x~ :x~ 0 lt <-? // 0 :x~ 0 eq <-? // :x~ inc endframe} 'adjust' >< 1 2 lt 3 adjust? inc! > 0 adjust > -1 adjust >",
        "{1 frame :x@ 2 :x~ :x~ 0 lt <-? // :x~ 1 endframe} 'adjust' >< -3 adjust > 3 adjust >",
        "{ {yes} > } hit$ 4 8 lt hit.? //",
        "{ ⟨v⟩private 0 v# 3 5 le v;? // v~ > } go$ go.",
    ]:
        compare_program((core + body).encode())
    for bad in [
        "1 2 lt 5 dup? >", "1 2 lt 5 inc? dup! >", "1 2 lt 5 missing? >",
        "2 1 lt 3 4 drop? >", "1 2 lt 5 inc? missing! >", "3 gt 2 inc? >",
        # The condition can change, so both actions may execute in sequence.
        "{1 frame :x@ :x~ abs endframe} 'dist' >< 5 0 gt 7 dist? dup! >",
        "{1 frame :x@ :x~ abs dup endframe} 'dist' >< 5 0 gt 7 dist? dup! >",
        "{1 frame :x@ 1 :x~ 0 lt <-? // 1 2 endframe} 'bad' >< 4 bad >",
        "{1 frame :x@ 1 :x~ 0 lt <-! // :x~ 2 eq <-? // 1 endframe} 'bad' >< 2 bad >",
    ]:
        execute(compiler, (core + bad).encode(), 2)
    ordered = (root / "examples/ordered-pair.s").read_bytes()
    for pair in [(2, 9), (9, 2), (-3, -3), (2147483647, -2147483648)]:
        compare_program(ordered, ("%d\n%d\n" % pair).encode())
    print("Live predicates, nested calls, early result lines and guarded scripts passed")
    for sample in [b"17\n", b"-5\n", b"5\n"]:
        compare_program((root / "examples/frames.s").read_bytes(), sample)
    unary = "{1 frame :x@ :x~ 3 * =~ endframe} triple$ "
    word = "{1 frame :x@ :x~ 3 * =~ endframe} 'triple' >< "
    for body in [
        word + "5 3 + =~ triple >",
        "{1 frame :x@ 9 :x# :x~ endframe} mixed$ 4 mixed.. >",
        "{1 frame :x@ 9 :x# :x~ endframe} 'mixed' >< 4 mixed >",
        "{ x~ > } show$ 1 x# show. 5 x@ show. 6 x# show. x; x~ >",
        "1 x# 2 row l row 0 x [l] 3 x# x~ > row 1 x [l] x~ >",
        "{ ⟨x⟩private 1 x# x~ > 8 x@ x~ > } show$ 2 show.",
        "{ i; i~ > } tick$ 0 i# 0 tick. 3 tick. i~ >",
        "{ :temp; :temp~ > } tick$ 3 tick.",
        "{ 5 > } tick$ 2 3 add tick.",
        "{ i; } tick$ { 3 tick. } batch$ 0 i# 4 batch. i~ >",
        unary + "10 4 triple. add >",
        word + "{1 frame :x@ :x~ triple triple endframe} 'times9' >< 7 times9 >",
        word + "{ {script} > } triple$ 5 triple > triple.",
        "{2 frame :b@ :a@ :a~ :b~ - =~ endframe} 'difference' >< 6 4 difference >",
        unary + "5 triple.. triple.. >",
        unary + "4 >",
        unary + "7 x# x~ triple.. answer# answer~ > x~ >",
        "{2 frame :b@ :a@ :a~ :b~ - =~ endframe} diff$ 31 9 diff. >",
        "{3 frame :c@ :b@ :a# :a~ :b~ - =~ :part# :part~ :c~ - =~ endframe} diff$ 31 9 3 diff.. >",
        "{ ⟨x⟩private 1 frame x# x~ endframe } identity$ -2147483648 identity.. >",
        unary + "{1 frame :amount@ :amount~ triple.. 4 + =~ endframe} outer$ 7 outer.. >",
        "{ ⟨x adjust⟩private 1 frame x@ {1 frame :x@ :x~ 2 * =~ endframe} adjust$ "
        "x~ adjust.. x~ + =~ endframe} total$ 91 x# 7 total.. > x~ >",
    ]:
        compare_program((core + body).encode())
    compare_program((core + unary + "input <_ input~ triple.. >").encode(), b"-19\n")
    compare_program((core + "{ 7 > } tick$ count <_ count~ tick.").encode(), b"4\n")
    compare_program((core + "5 x# x <_ 6 x# x~ >").encode(), b"31\n")
    install(app, execute(compiler, (core + "{ 1 > } tick$ -1 tick.").encode()))
    execute(app, b"", 2)
    for bad in [
        word + word + "5 triple >",
        word + "triple >",
        word + "5 triple.. >",
        word.replace("'triple'", "'frame'") + "5 frame >",
        "{1 frame :x@ :x~ endframe} 'unknown' > 5 unknown >",
        unary + "5 triple. >", unary + "triple.. >", unary + "1 1 == triple.? //",
        "{2 frame :b@ :a@ :b~ endframe} diff$ 8 diff.. >",
        "{2 frame :b# :a# :a~ endframe} diff$ 1 2 diff. >",
        "{1 frame global@ global~ endframe} leak$ 2 leak.. >",
        "{1 frame :x@ missing~ endframe} broken$ 3 broken.. >",
        "{1 frame :x@ :x~} broken$ 3 broken.. >",
        "{1 frame :x@ :x~ 1 == <-? // :x~ endframe} broken$ 3 broken.. >",
        "{1 frame :x@ :x~ recurse.. endframe} recurse$ 7 recurse.. >",
    ]:
        execute(compiler, (core + bad).encode(), 2)

    for body in [
        "6 dup mul >",
        "7 9 min > 9 7 min > 3 3 min >",
        "7 9 max > 9 7 max > 3 3 max >",
        "-19 8 _min > -19 8 _max >",
        "-3 abs > 0 abs > 2147483647 abs >",
        "13 -4 abs 7 min 1 max mul >",
        "11 _R# _R~ -6 abs add > 23 _R# 7 abs > _R~ >",
        "{1 frame :v@ :v~ abs 5 min endframe} 'clamp' >< -8 clamp > 3 clamp >",
        "4 7 swap sub >",
        "9 7 2 rot sub mul >",
        "4 9 over sub add >",
        "4 9 tuck sub mul >",
        "9 7 nip > 5 4 drop >",
        "7 8 head@ head~ + =~ answer# answer~ >",
        "{1 frame :x@ :x~ dup inc endframe} pair$ 8 pair.. >",
        "{1 frame :x@ :x~ dup inc endframe} 'pair' >< 8 pair sub >",
        "{2 frame :y@ :x@ :y~ :x~ endframe} flip$ 4 8 flip. sub >",
        "9 4 sub 2 3 mul add > _R~ >",
        "8 _R# _R~ 7 3 sub add >",
        "10 7 3 sub add >",
        "-17 5 mod inc neg dec >",
        "4 1 _sub 2 _mul _inc >",
        word + "9 3 2 add triple sub >",
        "{1 frame :x@ :x~ 2 mul 3 add endframe} step$ 7 step.. step.. >",
    ]:
        compare_program((core + body).encode())
    for data in [b"-42\n", b"0\n", b"1234\n"]:
        compare_program((root / "examples/core-arithmetic.s").read_bytes(), data)
    for bad in ["abs >", "1 min >", "max >", "1 add >", "1 0 div >", "5 2 pow >", "1 2 unknown >"]:
        execute(compiler, (core + bad).encode(), 2)
    for invalid in ["2147483647 inc >", "-2147483648 neg >", "-2147483648 abs >", "7 0 mod >"]:
        install(app, execute(compiler, (core + invalid).encode()))
        assert execute(app, b"", 2) == b"integer overflow or invalid divisor\n"

    # Change one instruction in a private copy of the library. The
    # rebuilt compiler must follow the body even with the spelling intact.
    def packed(data):
        return b"".join(b" ".join(str(n).encode() for n in data[i:i+32]) + b" fileBytes l\n"
                        for i in range(0, len(data), 32))

    library = (root / "core/std/core.s").read_bytes()
    changed = library.replace(b"_R \\+ _R~", b"_R \\- _R~", 1)
    assert changed != library and source.count(packed(library)) == 1
    alternate = work / "alternate"
    install(alternate, execute(compiler, source.replace(packed(library), packed(changed))))
    install(app, execute(alternate, b"std/core.s. 9 4 add > 5 2 mul 3 add >"))
    assert execute(app, b"").split() == [b"5", b"7"]
    # One source comparison can feed a quoted choice, a frame return
    # and a second choice. Resolve each guard against the new operands.
    changed = library.replace(b"2 \\( \\<< \\)", b"2 \\( \\>> \\)", 1)
    assert changed != library
    install(alternate, execute(compiler, source.replace(packed(library), packed(changed))))
    install(app, execute(alternate, b"std/core.s. {1 frame :v@ 7 :v~ 1 lt <-? // 9 endframe} 'pick' >< "
                                    b"1 2 lt {4} {5} if > 2 pick > 0 pick > 3 2 lt {6} {8} if >"))
    assert execute(app, b"").split() == [b"5", b"7", b"9", b"6"]
    compare_program(b"std/core.s. 12 inc 5 dec add > 6 _R# _R~ 4 3 add add > 5 inc inc >")
    compare_program(b"std/core.s. {inc inc} 'twice' >< 8 twice > 2 inc 5 twice sub >")
    execute(compiler, b"std/core.s. 1 2 add > 4 add >", 2)
    execute(compiler, b"std/core.s. 1 2 lt {4} {5} if > 4 lt {4} {5} if >", 2)
    print("Cached core operations, changed definitions, guards and per-call arity checks passed")
    # Same word spelling, different write slot. All three hits must
    # be selected before inc starts overwriting the threshold.
    line.write_bytes(definitions)
    # Rebind the real core arithmetic slot to a visible name. A miss
    # cannot publish a result, even after a group containing matches.
    visible = library.replace(b"_R ", b"latest ").replace(b"_R~", b"latest~")
    install(alternate, execute(compiler, source.replace(packed(library), packed(visible))))
    for threshold in ("127", "cutoff~"):
        body = (f"std/line.s. 127 cutoff# 7 latest# row byte_stdin row spill "
                f"{{{threshold} gt}} filter {{2 mul inc}} map sum > latest~ >").encode()
        install(app, execute(alternate, body))
        assert bytes.fromhex("66 0f d7 cc") in app.read_bytes()
        for data in (bytes(130), b"\xff"+bytes(129), b"\x81"+bytes(14)+b"\xed"+bytes(99),
                     bytes(50)+b"\xf0"+bytes(15)+b"\x82"+bytes(32), b"\xff"*524288):
            hits = [2*x+1 for x in data if x>127]
            assert list(map(int,execute(app,data).split())) == [sum(hits), hits[-1] if hits else 7]
        # When the first test misses, the destination may still be
        # absent. Check later hits in the packed body and scalar tail.
        unbound = body.replace(b"7 latest# ", b"").replace(b"sum > latest~ >", b"sum total# latest~ >")
        install(app, execute(alternate, unbound))
        assert byte_sums in app.read_bytes()
        for data in (b"", b"\x00", bytes(18), bytes(513)):
            assert execute(app, data, 2) == b"uninitialized binding\n"
        for at in (0, 1, 2, 15, 16, 17, 31, 32, 33, 64, 65, 66):
            data = bytes(at) + b"\x80" + bytes(66-at)
            assert int(execute(app, data)) == 257
    for bound in (0, 127):
        body = filtered_fold("sub", str(bound), "eq")
        body = body.replace(b"row byte_stdin", b"88 latest# row byte_stdin") + b" latest~ >"
        install(app, execute(alternate, body))
        assert byte_sums in app.read_bytes()
        for data in (b"", b"\xff"*80, b"\xff"+bytes([bound])*32+b"\xff"*48):
            total = 7 - bound * data.count(bound)
            assert list(map(int, execute(app, data).split())) == [total, total if bound in data else 88]
    alias = library.replace(b"1 _R \\+ _R~", b"1 cutoff \\+ cutoff~", 1)
    assert alias != library
    install(alternate, execute(compiler, source.replace(packed(library), packed(alias))))
    install(app, execute(alternate, b"std/line.s. 0 cutoff# 1 2 3 row l row spill "
                                    b"{cutoff~ gt} filter {inc} map sum > cutoff~ >"))
    assert execute(app, b"").split() == [b"9", b"4"]
    install(app, execute(alternate, chain.replace(b"127 cutoff# row byte_stdin", b"0 cutoff# 1 2 3 row l")
                         + b" cutoff~ >"))
    line.unlink()
    assert execute(app, b"").split() == [b"15", b"7"]
    for original, replacement, result in [
        (b"neg?", b"inc?", b"-2"),
        (b"0 \\<<", b"0 \\>>", b"-3"),
        (b"neg?", b"unknown?", None),
        (b"neg?", b"abs?", None),
        (b"neg?", b"dup?", None),
        (b"neg?", b"drop?", None),
    ]:
        changed = library.replace(original, replacement, 1)
        assert changed != library
        install(alternate, execute(compiler, source.replace(packed(library), packed(changed))))
        if result is None:
            execute(alternate, b"std/core.s. 5 abs >", 2)
        else:
            install(app, execute(alternate, b"std/core.s. -3 abs >"))
            assert execute(app, b"").split() == [result]
    # The wrapper and selector must follow their actual dependencies.
    changed = library.replace(b"{} swap if", b"{} if", 1)
    install(alternate, execute(compiler, source.replace(packed(library), packed(changed))))
    install(app, execute(alternate, b"std/core.s. 3 1 2 lt {inc} unless >"))
    assert int(execute(app, b"")) == 4
    changed = library.replace(b"drop? nip! \\~", b"drop? dup! \\~", 1)
    install(alternate, execute(compiler, source.replace(packed(library), packed(changed))))
    execute(alternate, b"std/core.s. 3 1 2 lt {inc} {dec} if >", 2)
    print("Core source selection, branch shapes, dependency resolution and preserved arguments passed")

    # Inspect the actual x86-64 divisor check, not just the result.
    # The checked add and multiply still have to precede the division.
    divisor_guard = bytes.fromhex("85 c9 0f 8e")
    division = bytes.fromhex("99 f7 f9")
    derived = (root / "examples/derived-divisor.s").read_bytes()
    image = execute(compiler, derived)
    assert image.count(division) == 2 and divisor_guard not in image
    assert bytes.fromhex("01 c8 0f 80") in image and bytes.fromhex("0f af c1 0f 80") in image
    for value in [-2147483648, -17, -1, *range(15), 2147483647]:
        compare_program(derived, f"{value}\n".encode())
    copied = derived.replace(b"position~ width~ mod", b"width~ saved# 0 width# position~ saved~ mod")
    assert divisor_guard not in execute(compiler, copied)
    compare_program(copied, b"-121\n")
    # Zero is reachable through the remainder, a write, a call or a
    # missing branch. None can reuse a prior positive sign proof.
    for body, sample in [
        ("input <_ input~ 7 mod width# 31 width~ mod >", b"7\n"),
        ("1 width# 0 width# 31 width~ mod >", b""),
        ("input <_ 2 width# input~ width# 31 width~ mod >", b"0\n"),
        ("{0 width#} reset$ 3 width# reset. 31 width~ mod >", b""),
        ("{0 width#} reset$ 3 width# 1 1 == reset.? // 31 width~ mod >", b""),
        ("{31 width~ mod >} offset$ 0 width# offset.", b""),
        ("input <_ input~ 3 mul width# 31 width~ mod >", b"-1\n"),
    ]:
        image = execute(compiler, (core + body).encode())
        assert image.count(divisor_guard) == 1, body
        install(app, image)
        assert execute(app, sample, 2) == b"integer overflow or invalid divisor\n"
    for body in ["2147483647 inc 0 mul >", "1073741824 2 mul 1 mod >"]:
        install(app, execute(compiler, (core + body).encode()))
        execute(app, b"", 2)
    branch = (root / "examples/branch-divisor.s").read_bytes()
    assert divisor_guard not in execute(compiler, branch)
    for value in [-2147483648, -4, 0, 2, 3, 4, 5, 2147483647]:
        compare_program(branch, f"{value}\n".encode())
    for expression in ["10 x~ 7 mod sub", "x~ 2 max 9 min dec", "x~ abs inc",
                       "1 x~ max", "x~ 7 mod 2 mul 2 add 1 sub"]:
        raw = (core + "x <_ " + expression + " width# x~ width~ mod >").encode()
        assert divisor_guard not in execute(compiler, raw), expression
        for value in [-17, -1, 0, 1, 7, 13]:
            compare_program(raw, f"{value}\n".encode())
    for expression, value in [
        ("6 x~ 7 mod sub", -1), ("x~ 0 max", -1), ("x~ 1 min", 0),
        ("x~ abs", 0), ("x~ 2 max 2 sub", 1), ("x~ -2147483648 sub", -2147483648),
        ("x~ 1 max width# 0 width@ 9", 3),
    ]:
        raw = (core + "x <_ " + expression + " width# x~ width~ mod >").encode()
        image = execute(compiler, raw)
        assert image.count(divisor_guard) == 1, expression
        install(app, image)
        execute(app, f"{value}\n".encode(), 2)
    for expression in ["2147483647 -1 sub", "-2147483648 1 sub", "-2147483648 abs"]:
        install(app, execute(compiler, (core + expression + " 1 max >").encode()))
        execute(app, b"", 2)
    print("Interval joins, snapshots, intermediate overflow and invalidation passed")

    correlated = (root / "examples/residue-divisor.s").read_bytes()
    assert divisor_guard not in execute(compiler, correlated)
    for value in [-2147483648, *range(-7, 8), 2147483647]:
        compare_program(correlated, f"{value}\n".encode())
    # A complete residue domain can prove the square is nonnegative.
    # With no increment its middle value is zero. Exercise every point.
    for period in range(2, 17):
        center = period // 2
        for bias in [0, 1]:
            raw = (core + f"x <_ x~ {period} mod {center} sub dup mul {bias} add "
                   "width# 37 width~ mod >").encode()
            image = execute(compiler, raw)
            assert image.count(divisor_guard) == 1 - bias, raw
            install(app, image)
            for point in range(period):
                width = (point - center) ** 2 + bias
                result = execute(app, f"{point}\n".encode(), 0 if width else 2)
                if width:
                    assert int(result) == 37 % width
    prefix = core + "x <_ x~ 7 mod 3 sub k# k~ saved# "
    for terms, data in [
        ("saved~ k~ mul", b"3\n"),
        ("0 k# saved~ k~ mul", b"4\n"),
        ("y <_ y~ 7 mod 3 sub k# saved~ k~ mul inc", b"4\n2\n"),
        ("{0 k#} reset$ reset. saved~ k~ mul", b"2\n"),
        ("x~ 17 mod 8 sub dup mul", b"8\n"),
    ]:
        raw = (prefix + terms + " width# 37 width~ mod >").encode()
        image = execute(compiler, raw)
        assert image.count(divisor_guard) == 1, terms
        install(app, image)
        assert execute(app, data, 2) == b"integer overflow or invalid divisor\n"
    install(app, execute(compiler, (prefix + "k~ 2147483647 add 0 mul inc >").encode()))
    execute(app, b"5\n", 2)
    print("Correlated variable divisors, independent inputs and every residue through 16 passed")

    paired = (root / "examples/paired-periods.s").read_bytes()
    copied = paired.replace(b"sample~ 6", b"sample~ saved# sample~ 6").replace(
        b"sample~ 4", b"sample <_ saved~ 4")
    for raw in (paired, copied):
        assert divisor_guard not in execute(compiler, raw)
        for value in (-2147483648, *range(-12, 12), 2147483647):
            compare_program(raw, f"{value}\n0\n".encode())
    for change, data in [(b"sample <_ sample~ 4", b"3\n0\n"),
                         (b"other <_ other~ 4", b"3\n0\n"),
                         (b"sample~ 4", b"1\n")]:
        raw = paired.replace(b"sample~ 4", change)
        if raw == paired:
            raw = raw.replace(b"7 sub", b"6 sub")
        image = execute(compiler, raw)
        assert image.count(divisor_guard) == 1
        install(app, image)
        assert execute(app, data, 2) == b"integer overflow or invalid divisor\n"
    # Independently enumerate every period pair. A cycle longer than
    # the row budget must not be truncated to its first 16 samples.
    for a in range(2, 17):
        for b in range(2, 17):
            raw = (core + f"x <_ x~ {a} mod {a+1} sub x~ {b} mod 4 add mod "
                   "width# 37 width~ mod >").encode()
            period = lcm(a, b)
            widths = [(i % a - a - 1) % (i % b + 4) for i in range(period)]
            proven = period <= 16 and all(widths)
            assert execute(compiler, raw).count(divisor_guard) == int(not proven), (a, b)
    print("All 225 paired periods, overwritten sources and independent inputs passed")

    strides = (root / "examples/disjoint-strides.s").read_bytes()
    assert divisor_guard not in execute(compiler, strides)
    for point in (-2147483648, *range(-6, 7), 2147483647):
        compare_program(strides, f"{point}\n".encode())
    # Either order of two disjoint ranges gives a new domain. A copy
    # keeps its identity after a write to the source.
    for width in (1, 2, 7, 8, 9):
        for order in ("lt", "gt"):
            raw = (core + f"x <_ x~ 0 {order} {{x~ {width} mod {width} sub}} "
                   f"{{x~ {width} mod inc}} if k# k~ saved# 0 k# "
                   "saved~ saved~ mul divisor# 37 divisor~ mod >").encode()
            image = execute(compiler, raw)
            assert image.count(divisor_guard) == int(width * 2 > 16), raw
            for value in (-width, -1, 0, 1, width):
                compare_program(raw, f"{value}\n".encode())
    # Combining unrelated branches pointwise could hide a zero.
    for body, sample in [
        ("x <_ x~ 0 lt {-3} {x~ 3 mod dec} if dup mul", b"1\n"),
        ("x <_ x~ 0 lt {-3} {4} if k# 0 k# k~ dup mul", b"1\n"),
        ("x <_ y <_ x~ 0 lt {-1} {1} if a# y~ 0 lt {-1} {1} if b# "
         "a~ b~ mul inc", b"-1\n1\n"),
        ("x <_ x~ 0 lt {-2147483648} {2147483647} if dup mul", b"0\n"),
    ]:
        image = execute(compiler, (core + body + " width# 37 width~ mod >").encode())
        assert image.count(divisor_guard) == 1, body
        install(app, image)
        execute(app, sample, 2)
    # For 0 <= k < 5, (2*k+3) mod (k+2) is always k+1.
    # Changing both offsets makes only the interior point k=2 zero.
    for numerator, divisor, guards in [(3, 2, 0), (1, 3, 1)]:
        body = (core + f"x <_ x~ 5 mod k# k~ 2 mul {numerator} add "
                f"k~ {divisor} add mod width# 37 width~ mod >").encode()
        image = execute(compiler, body)
        assert image.count(divisor_guard) == guards
        install(app, image)
        for value in range(-5, 5):
            if guards and value % 5 == 2:
                execute(app, f"{value}\n".encode(), 2)
            else:
                compare_program(body, f"{value}\n".encode())
    print("Disjoint joins, independent choices, variable remainders and interior zeros passed")

    reduction = (root / "examples/remainder-sum.s").read_bytes()
    for data in [b"0\n0\n", b"17\n-7\n", b"33\n-2147483648\n"]:
        compare_program(reduction, data)
    # The first pass checks bindings. Subsequent passes compare
    # r8d and r9d and write every changed slot back at the exit.
    register_test = bytes.fromhex("45 39 c8 0f")
    image = execute(compiler, reduction)
    assert register_test in image
    install(app, image)
    assert execute(app, b"2\n2147483646\n", 2) == b"integer overflow or invalid divisor\n"
    for guard in ["== <-?", "<< <-!", ">>= <-?"]:
        body = ("{ i~ bound~ " + guard + " // "
                "a~ b~ + =~ a# c; d; i; again.. } again$ "
                "0 i# 3 bound# 1 a# 2 b# 3 c# 4 d# again. "
                "a~ b~ > c~ d~ > i~ > 6 bound# again. a~ > c~ d~ >")
        raw = (core + body).encode()
        assert register_test in execute(compiler, raw)
        compare_program(raw)
    for body in [
        "{ i~ limit~ == <-? // a; b; c; d; e; i; go.. } go$ "
        "0 i# 2 limit# 0 a# 0 b# 0 c# 0 d# 0 e# go. e~ >",
        "{ a; } step$ { i~ limit~ == <-? // step. i; go.. } go$ "
        "0 i# 3 limit# 5 a# go. a~ >",
        "{ i~ limit~ == <-? // a; i; go.. } go$ "
        "0 i# 3 limit# 4 a@ 2 a# go. a~ >",
    ]:
        raw = (core + body).encode()
        assert register_test not in execute(compiler, raw)
        compare_program(raw)
    for initial in ("", "99 value# "):
        body = ("{ i~ bound~ == <-? // i~ value@ i; go.. } go$ "
                "0 i# 4 bound# " + initial + "go. value~ >")
        raw = (core + body).encode()
        assert (register_test in execute(compiler, raw)) == (not initial)
        compare_program(raw)
    lazy = (core + "{ i~ bound~ == <-? // x~ i~ + =~ x# i; go.. } go$ "
            "0 i# bound <_ go. 7 x# x~ >").encode()
    install(app, execute(compiler, lazy))
    assert execute(app, b"0\n").split() == [b"7"]
    assert execute(app, b"1\n", 2) == b"uninitialized binding\n"
    print("Checked register loops, signed exits, writeback, zero trips and fallbacks passed")
    for bit in range(31):
        base = 1 << bit
        raw = (core + f"x <_ x~ {base} mod >").encode()
        image = execute(compiler, raw)
        mask = base - 1
        expected = (bytes([0x83, 0xe0, mask]) if mask <= 127 else
                    bytes([0x25]) + mask.to_bytes(4, "little"))
        assert expected in image and division not in image, bit
        install(app, image)
        for value in [-2147483648, -base, -1, 0, base + 1, 2147483647]:
            assert int(execute(app, f"{value}\n".encode())) == value % base
    for body in ["8 width# -11 width~ mod >", "4 4 add width# -11 width~ mod >"]:
        raw = (core + body).encode()
        assert division not in execute(compiler, raw)
        compare_program(raw)
    for body in ["8 width# 7 width# -11 width~ mod >",
                 "7 width@ 8 width# -11 width~ mod >",
                 "7 width@ 8 width# -11 width~ add >"]:
        raw = (core + body).encode()
        if "mod" in body:
            assert division in execute(compiler, raw)
        compare_program(raw)
    print("All 31 positive power-of-two divisors, rebinding and mixed operands passed")

    # Compile actual declarations from disk and run with all module
    # files removed. Repeat through each generation before removal.
    (work / "table.s").write_bytes((root / "examples/table.s").read_bytes())
    scoped = (root / "examples/scoped.s").read_bytes()
    example.write_bytes(scoped)
    expected = check_output([cli, "run", example], cwd=work)
    images = [execute(work / name, scoped) for name in ["slangc", "generation2", "generation3"]]
    assert images[0] == images[1] == images[2]
    install(app, images[2])
    (work / "table.s").unlink()
    assert execute(app, b"") == expected
    execute(compiler, scoped, 2)

    def module(name, body):
        (work / name).write_text(body)

    def imports(body):
        return ("std/modules.s. " + body).encode()

    module("mixed.s", "{apply} {drop 3 x# 5 x@ 7 x# x~ >} module")
    execute(compiler, imports("{mixed.s} {apply} {3 apply.} using"), 2)
    module("leaf.s", "{emit} {drop {from leaf} >} module")
    module("pair.s", "{twice} {drop {leaf.s} {emit} {emit. emit.} using} module")
    module("num.s", "{scale} {drop input~ 3 * =~ result#} module")
    module("choose.s", """{first second} { ⟨action⟩private action@
        {~action~} {first} same {one} >? // {two} >! // } module""")
    module("literal.s", """{first} { ⟨action⟩private action@
        {~action~} {:first} same {wrong} >? // {literal} >! // } module""")
    for body in [
        "{literal.s} {first} {first.} using",
        "{leaf.s} {emit} {emit..} using",
        "{mixed.s} {apply} {apply.} using",
        "{leaf.s} {emit} {{unused} >} using",
        "{pair.s} {twice} {twice.} using {leaf.s} {emit} {emit.} using",
        "{leaf.s} {emit} {{leaf.s} {emit} {emit.} using emit.} using",
        "{ {outer} > } emit$ {leaf.s} {emit} {emit.} using emit.",
        "{choose.s} {second first} {first. second. first.} using",
    ]:
        compare_program(imports(body))
    compare_program(b"{intro} // " + imports("input <_ {num.s} {scale} {scale.} using result~ >"), b"-42\n")

    # Zero skips the second lookup. Positive private repetitions
    # fail even when a global script shares the same spelling.
    for prefix, suffix in [
        ("std/core.s. {22 >} tick$ { ⟨tick⟩private {11 >} tick$ ".encode(), b" tick. } go$ go. 6 >"),
        (imports("{leaf.s} {emit} {"), b" emit.} using 6 >"),
    ]:
        compare_program(prefix + b"0" + suffix)
        for count in (b"1", b"2"):
            raw = prefix + count + suffix
            example.write_bytes(raw)
            failure = run([cli, "run", example], capture_output=True, cwd=work, timeout=5)
            assert failure.returncode and b"no script or file named" in failure.stderr
            execute(compiler, raw, 2)
        execute(compiler, prefix + b"count <_ count~" + suffix, 2)

    module("pairing.s", "{neighbors} {drop 1 frame :x@ :x~ dup inc endframe} module")
    compare_program(imports("{pairing.s} {neighbors} {7 neighbors.. add >} using"))
    module("math.s", "{difference} {drop 2 frame :y@ :x@ :x~ :y~ - =~ endframe} module")
    module("times.s", "{triple} {drop 1 frame :x@ :x~ 3 * =~ endframe} module")
    compare_program(imports("input <_ {math.s} {difference} {input~ 5 difference. saved#} using "
                            "{times.s} {triple} {saved~ triple.. >} using "
                            "{math.s} {difference} {2 saved~ difference.. >} using"), b"17\n")
    compare_program(imports("{times.s} {triple} {{unused} >} using"))
    execute(compiler, imports("{math.s} {difference} {2 difference.. >} using"), 2)

    module("a.s", "{alpha} {drop {b.s} {beta} {beta.} using} module")
    module("b.s", "{beta} {drop {./a.s} {alpha} {alpha.} using} module")
    module("self.s", "{callme} {drop {./self.s} {callme} {} using} module")
    (work / "invalid.s").write_bytes(b"{emit} {drop {\xff} >} module")
    module("twice.s", "{emit emit} {drop} module")
    module("inert.s", "{outside} {bad} w {emit} {drop} module")
    module("bad.s", "{emit} {drop undefined.} module")
    for body, diagnostic in [
        ("{self.s} {callme} {} using", b"cyclic import"),
        ("{invalid.s} {emit} {} using", b"unsupported loop operand"),
        ("{a.s} {alpha} {} using", b"cyclic import"),
        ("{leaf.s} {emit} {} using {leaf.s} {other} {} using", b"unknown export"),
        ("{leaf.s} {emit emit} {} using", b"duplicate module name"),
        ("{twice.s} {emit} {} using", b"duplicate module name"),
        ("{inert.s} {emit} {} using", b"expected literal module declaration"),
        ("{bad.s} {emit} {} using", b"unresolved name"),
        ("{leaf.s} {emit} {} using emit.", b"unresolved name"),
        ("{../leaf.s} {emit} {} using", b"expected literal import"),
    ]:
        error = execute(compiler, imports(body), 2)
        assert diagnostic in error, (body, error)
    assert not (work / "outside").exists()
    print("Scoped scripts, linked modules, shadowing, cycles and source removal passed")

    for raw in [b"{", b"missing.", b"2147483648 >", b" " * 524289,
                b"{\x80}", b"{\xc0\x81}", b"{\xed\xa0\x80}", b"{\xf4\x90\x80\x80}", b"\xe1"]:
        execute(compiler, raw, 2)
    # Byte-only lists retain their layout through reads, misses, file
    # loads and output. A later numeric writer changes every access.
    indexed = b"row byte_stdin row 0 head [l] row -1 tail [l] head~ tail~ >"
    install(app, execute(compiler, indexed))
    assert execute(app, b"\x80\x00\xff").split() == [b"128", b"255"]
    for seed in (b"33 head@", b"9 head# 33 head@"):
        install(app, execute(compiler, b"std/core.s. " + seed + b" row byte_stdin row 4 head [l] 1 > head~ >"))
        assert execute(app, b"a").split() == [b"1", b"33"]
        assert execute(app, b"abcd\xff").split() == [b"1", b"255"]
    install(app, execute(compiler, b"row byte_stdin row -1 item [l] item~ >"))
    assert execute(app, b"\x00\xff").split() == [b"255"]
    install(app, execute(compiler, b"row byte_stdin row byte_stdout 300 row 0 l= row 0 v [l] v~ >"))
    assert b"300" in execute(app, b"\xff")
    install(app, execute(compiler, b"row byte_stdin row byte_stdout"))
    for raw in [b"", bytes(range(256)) * 2048]:
        assert execute(app, raw) == raw
    execute(app, b"x" * 524289, 2)
    install(app, execute(compiler, b"line <_ {~line~} numbers /l row byte_stdin row byte_stdout"))
    assert execute(app, b"7 8\n\x00\xff") == b"\x00\xff"
    # Open through the freestanding reader while a decimal row still
    # has unread input buffered. A file refill must leave stdin intact.
    (work / "unit.s").write_bytes(bytes(range(256)) * 30)
    install(app, execute(compiler, b"row byte_stdin row byte_load row byte_stdout"))
    assert execute(app, b"unit.s") == (work / "unit.s").read_bytes()
    execute(app, b"unit.s\x00", 2)
    (work / "link.s").symlink_to(work / "unit.s")
    for filename in ["unit.s", "missing.s", "link.s", "../unit.s", "unit.s\x00tail", str(work / "unit.s")]:
        path = " ".join(str(b) for b in filename.encode())
        program = f"value <_ {path} data l data byte_load data byte_stdout rest byte_stdin rest byte_stdout"
        install(app, execute(compiler, program.encode()))
        if filename == "unit.s":
            assert execute(app, b"42\nrest") == (work / filename).read_bytes() + b"rest"
        else:
            execute(app, b"42\nrest", 2)
    for invalid in [b"-1", b"256"]:
        install(app, execute(compiler, b"7 " + invalid + b" row l row byte_stdout"))
        execute(app, b"", 2)

    print("Two byte-identical rebuilds, CLI agreement, UTF-8 and binary I/O passed")
    (work / "table.s").write_bytes((root / "examples/table.s").read_bytes())
    frames = (root / "examples/frames.s").read_bytes()
    for label, raw in [("numeric frames", frames), ("scoped module", scoped),
                       ("refiner", refiner), ("compiler", source)]:
        expected = execute(compiler, raw)
        times = []
        for _ in range(11):
            start = perf_counter()
            output = execute(compiler, raw)
            times.append((perf_counter() - start) * 1000)
            assert output == expected
        print(f"{label} source to ELF including launch and pipes: {median(times):.3f} ms")
