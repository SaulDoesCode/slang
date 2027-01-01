"""Rebuild from one executable and plain sources in an isolated tree."""
from pathlib import Path
from shutil import copyfile
from subprocess import run
from tempfile import TemporaryDirectory
from time import perf_counter
import sys

root = Path(__file__).resolve().parents[1]
seed = Path(sys.argv[1]).resolve()


def execute(tool, data, fail=False):
    result = run([tool], input=data, capture_output=True, cwd=work,
                 env={"PATH": ""}, timeout=10)
    if fail:
        assert result.returncode == 2 and result.stderr and not result.stdout
        return
    assert result.returncode == 0 and not result.stderr, result.stderr[:120]
    return result.stdout


def install(name, image):
    assert image.startswith(b"\x7fELF")
    path = work / name
    path.write_bytes(image)
    path.chmod(0o700)
    return path


def stage_rows(source):
    """Encode the public diagnostic protocol independently of the seed CLI."""
    reserved, selected, *commands = (work / "core/src/bend/vocabulary.txt").read_bytes().splitlines()
    words = b" ".join(commands).split()
    names = reserved.split()
    vocabulary = []
    for name in names:
        vocabulary.extend([-1, len(name), *name])
    for index, word in enumerate(words):
        vocabulary.extend([-2 - index, len(word), *word])
    header = " ".join(str(words.index(word)) for word in selected.split()).encode()
    row = " ".join(map(str, [*source, *vocabulary])).encode()
    return header + b"\n", b"%d\n%d\n%s\n" % (len(source), len(names), row)


def check_plan(planner):
    # State 1 inherits from 3, which inherits from 2. The first "a" wins.
    alphabet = b"0 " * 97 + b"1 1 " + b"0 " * 156 + b"0\n"
    rows = b"0 3 0 2\n1 0 1 0\n2 97 1 97 2\n0\n1 98 3\n1 97 2"
    order = [0] * 97 + [1, 2] + [0] * 157 + [3, 0, 2, 3, 1]
    header = b"".join(b"\n %d" % x for x in order)
    assert execute(planner, alphabet + rows) == (
        header + b"\n 0080 0100 0080\n 0080 0280 0300\n 0080 0100 0300\n 0080 0280 0300")
    for invalid in (b"0 2 1\n0 0 0\n0\n0\n0", b"0\n2\n0", b"0\n0\n1 96 0",
                    b"0\n0\n1 97 1", b"0\n0\n1 97", b"0 0\n1 0\n0\n1 98 -1"):
        execute(planner, alphabet + invalid, fail=True)


def check_layouts(unit, weighted):
    assert execute(unit, b"unit\n256\n0 1 0") == b"\n 0\n 0000\n 0081\n 0002"
    assert execute(weighted, b"weighted\n7\n0 1\n0 -2147483648\n0 2147483647") == (
        b"\n 7\n 0000\n 0180\n 0000000000000000\n 00000080ffffff7f")
    # Check the decimal slow path across input refills, including partial UTF-8.
    for space in (9, 11, 12, 13, 32, 0x85, 0xa0, 0x1680, *range(0x2000, 0x200b),
                  0x2028, 0x2029, 0x202f, 0x205f, 0x3000):
        data = b"unit\r\n+16\r\n1".ljust(4095) + chr(space).encode() + b"+0\t1\r\n"
        assert execute(unit, data) == b"\n 0\n 0080\n 1000\n 2080"
    for bad in (b"\xc2", b"\xe2\x80", b"\xe2\x80\x8b", b"\xc0\xa0", b"\xe3\x80\x81",
                b"\x00", b"+", b"-"):
        execute(unit, b"unit\n2\n0" + bad + b"1\n", fail=True)
    for bad in (b"1\n0", b"1\n0 1", b"1\n+-1\n0", b"1\n0\n2147483648"):
        execute(weighted, b"weighted\n1\n" + bad, fail=True)


def check_words(compiler):
    # Every bit pattern in either half, including both signed endpoints.
    writer = (work / "core/src/bend/word-bytes.s").read_bytes()
    source = b"std/core.s.\n" + writer + b"""
{ at~ count~ eq <-? //
  values at~ value [l] dword.
  image patch #l space32. write32.
  at; encode.. } encode$
row <_ {~row~} values /l values count #l
0 at# encode. image byte_stdout
"""
    tool = install("words", execute(compiler, source))
    values = [(high << 16) + ((high + 32768) & 65535)
              for high in range(-32768, 32768)]
    expected = b"".join(v.to_bytes(4, "little", signed=True) * 2 for v in values)
    assert execute(tool, " ".join(map(str, values)).encode()) == expected


def check_stages(stages, source, compiler):
    spans = execute(stages["scan"], b"97 32 123 945 32 128640 125 32 98\n")
    assert spans.split() == b"0 1 2 7 8 9".split()
    _, operands = stage_rows(b"17 >")
    assert execute(stages["operands"], operands).split() == b"2 17 3 0".split()
    header, rows = stage_rows(source)
    image = bytes(map(int, execute(stages["loops"], header + rows).split()))
    assert image == execute(compiler, source), "staged and direct compiler rebuilds differ"


with TemporaryDirectory() as tmp:
    work = Path(tmp)
    stage_names = ("scan", "operands", "loops", "walk-plan", "walk-unit", "walk-weighted", "walk-refine")
    manifests = [(root / "tools" / (name + ".sources")).read_bytes()
                 for name in ("compiler", "imports", *stage_names)]
    def stage_file(part):
        (work / part.parent).mkdir(parents=True, exist_ok=True)
        copyfile(root / part, work / part)

    native_manifest = (root / "tools/build.sources").read_bytes()
    for manifest in [*manifests, native_manifest]:
        for line in manifest.decode().splitlines():
            if line.startswith("!"):
                continue
            part = Path(line.lstrip("@+&"))
            stage_file(part)
            if line.startswith("&"):
                for filename in (work / part).read_text().splitlines():
                    stage_file(Path(filename))
    compiler = install("seed", seed.read_bytes())
    builder = (root / "tools/package.s").read_bytes() + (root / "tools/source-output.s").read_bytes()
    copyfile(root / "examples/table.s", work / "table.s")
    program = (root / "examples/scoped.s").read_bytes()
    previous = None
    # An older emitter can generate different code on the first pass.
    # Allow one bootstrap pass, then require two identical rebuilds.
    matching = "--match-seed" in sys.argv
    for generation in range(3 if matching else 4):
        start = perf_counter()
        package = install("package", execute(compiler, builder))
        source, checker, *diagnostics = (execute(package, data) for data in manifests)
        compiler = install("slangc", execute(compiler, source))
        graph = install("check-imports", execute(compiler, checker))
        stages = {name: install(name, execute(compiler, raw))
                  for name, raw in zip(stage_names, diagnostics)}
        elapsed = 1000 * (perf_counter() - start)
        check_stages(stages, source, compiler)
        check_plan(stages["walk-plan"])
        # Equal weight pairs, but only states 1 and 2 share a successor class.
        request = b"refine\n1\n0 0 0 1\n0 0 0 0\n0\n3\n3\n3\n"
        assert execute(stages["walk-refine"], request).split() == b"0 1 1 2".split()
        check_layouts(stages["walk-unit"], stages["walk-weighted"])
        assert execute(graph, b"table.s\n").split() == [b"1", b"modules", b"checked"]
        app = install("app", execute(compiler, program))
        output = execute(app, b"")
        assert b"Name" in output
        state = (source, checker, package.read_bytes(), compiler.read_bytes(),
                 graph.read_bytes(), app.read_bytes(), output,
                 *diagnostics, *(path.read_bytes() for path in stages.values()))
        if previous is not None and (matching or generation >= 2):
            assert state == previous
        previous = state
        print(f"Rebuilt builder, compiler, checker and {len(stages)} stages, generation {generation+1} in {elapsed:.3f} ms")
    check_words(compiler)
    # Compile each manifest directly and also compare two generations
    # of the builder itself. No executable is on PATH during either run.
    direct = install("slang-build", execute(compiler, execute(package, native_manifest)))
    for generation in range(2):
        image = execute(direct, native_manifest)
        assert image == direct.read_bytes()
        direct = install(f"builder{generation}", image)
        for manifest, stage in zip(manifests, (compiler, graph, *stages.values())):
            assert execute(direct, manifest) == stage.read_bytes()
    for program_source in (b"missing.", b"{", b"\xff", b"2147483648 >"):
        (work / "broken.s").write_bytes(program_source)
        execute(direct, b"broken.s\n!\n", fail=True)
    print(f"Direct manifest builds reproduced all {len(manifests)} stages and two builder generations")
    # The decimal reader must preserve both signed endpoints. A raw
    # operand rejection goes to stdout before any rows are published.
    _, numbers = stage_rows(b"-2147483648 2147483647 >")
    assert execute(stages["operands"], numbers).split() == b"2 -2147483648 2 2147483647 3 0".split()
    for invalid in (b"-2147483649 >", b"2147483648 >", b"01 >", b"-0 >", b"0 :private#"):
        _, rows = stage_rows(invalid)
        rejected = run([stages["operands"]], input=rows, cwd=work,
                       env={"PATH": ""}, capture_output=True, timeout=5)
        assert rejected.returncode == 2 and not rejected.stderr
        assert rejected.stdout.strip() == b"unsupported loop operand"
    # The refiner uses the same unmodified source as --refine-loops.
    prelude = b"std/core.s.\n"
    stage_sources = dict(zip(stage_names, diagnostics))
    refiner = stage_sources.pop("walk-refine")
    assert refiner.strip() == (work / "examples/standalone-refine.s").read_bytes().strip()
    for raw in (builder, source, checker, *stage_sources.values()):
        assert raw.startswith(prelude) and raw.count(prelude) == 1
    execute(compiler, source.removeprefix(prelude), fail=True)
    table = execute(package, b"@core/src/bend/vocabulary.txt\n!diagnose.").removesuffix(b"diagnose.\n")
    assert table in source and table not in stage_sources["loops"]

    scoped = install("scoped-compiler", execute(compiler, source))
    scoped_builder = install("scoped-package", execute(scoped, builder))
    for manifest, raw in zip(manifests, [source, checker, *diagnostics]):
        assert execute(scoped_builder, manifest) == raw
    for sample in (b"17 >", source, *diagnostics, program, b"std/core.s. {inc} 'next' >< 5 next >"):
        check_stages(stages, sample, scoped)
    law = (root / "examples/law-scoped.s").read_bytes()
    check_stages(stages, law, scoped)
    assert execute(install("curve", execute(scoped, law)), b"") == b"\n fits\n 2\n 14\n 6\n 14"
    for bad in (b"std/core.s. unknown.", b"{ :a~ > } f$ f.", b"\xff"):
        header, rows = stage_rows(bad)
        failed = run([stages["loops"]], input=header + rows, cwd=work,
                     capture_output=True, env={"PATH": ""}, timeout=5)
        assert failed.returncode == 2 and b"127 69 76 70" not in failed.stdout
        execute(scoped, bad, fail=True)
    for generation in range(2):
        next_image = execute(scoped, source)
        assert next_image == scoped.read_bytes()
        scoped = install(f"scoped-{generation}", next_image)
    if matching:
        assert seed.with_suffix(".s").read_bytes() == source
        assert seed.read_bytes() == scoped.read_bytes()

    assert execute(scoped, source) == compiler.read_bytes()
    assert execute(scoped, program) == app.read_bytes()
    quoted = (root / "examples/quoted-branches.s").read_bytes()
    assert execute(scoped, quoted) == execute(compiler, quoted)
    (work / "std").mkdir()
    copyfile(work / "core/std/line.s", work / "std/line.s")
    iterations = (root / "examples/line-iterations.s").read_bytes()
    image = execute(scoped, iterations)
    assert image == execute(compiler, iterations)
    signal = (root / "examples/signal-window.s").read_bytes()
    pipeline = execute(scoped, signal)
    assert pipeline == execute(compiler, signal)
    energy = (root / "examples/sample-energy.s").read_bytes()
    check_stages(stages, energy, scoped)
    gathered = execute(scoped, energy)
    assert gathered == execute(compiler, energy)
    frames = (root / "examples/line-frames.s").read_bytes()
    check_stages(stages, frames, scoped)
    returned = execute(scoped, frames)
    (work / "std/line.s").unlink()
    assert execute(install("frames", returned), b"2\n-1 4 3 0\n") == b"\n 2 4 3\n -5\n 9"
    assert execute(install("energy", gathered), b"2\n-4 0 2 -7 3\n") == b"\n -4 -7 3\n 74 3"
    assert execute(install("signal", pipeline), b"2\n-4 0 2 -7 3\n").split() == [b"74", b"-2"]
    assert execute(install("iterations", image), b"3\n").split() == b"4 7 11 6".split()
    print(f"Scoped builder reproduced all {len(manifests)} sources and scoped compiler rebuilt twice")
    # Exercise the installed default and the old-seed route in a
    # checkout containing only the sources needed by the builder.
    for name in ("rebuild.sh", "package.s", "source-output.s", "package.sources", "build.sources", "compiler.sources", "imports.sources",
                 *(stage + ".sources" for stage in stage_names)):
        stage_file(Path("tools") / name)
    destination = work / "installed"

    def rebuild(*options, driver=compiler, fail=False):
        result = run(["sh", work / "tools/rebuild.sh", driver, destination, *options],
                     capture_output=True, cwd=work, timeout=15)
        assert (result.returncode != 0) == fail, result.stderr[:160]
        return {path.name: path.read_bytes() for path in destination.iterdir()}

    plain = rebuild("--plain")
    assert plain["slangc.s"] == source and plain["slangc"] == compiler.read_bytes()
    installed = rebuild(driver=seed)
    assert installed == plain
    assert installed["slang-build"] == direct.read_bytes()
    assert installed["package"] == package.read_bytes()
    assert execute(destination / "slang-build", manifests[0]) == installed["slangc"]
    # An older seed's first pass can differ. Its output must upgrade
    # to the exact same installation, including all diagnostic stages.
    bridge = rebuild("--plain", driver=seed)
    assert bridge["slangc.s"] == source
    assert rebuild(driver=destination / "slangc") == installed
    assert rebuild("--imports-only") == installed
    # Start with the builder alone. Change the emitter to insert a
    # harmless nop before the first instruction of every new image.
    # Only the second builder generation can contain that instruction.
    driver = destination / "slang-build"
    assert rebuild("--builder", driver=driver) == installed
    runtime = work / "core/src/bend/loop-runtime.s"
    original = runtime.read_bytes()
    start = b"49 219 image l  {ebx holds"
    assert original.count(start) == 1
    runtime.write_bytes(original.replace(start, b"144 " + start))
    first = execute(driver, native_manifest)
    upgraded = rebuild("--builder", driver=driver)
    assert upgraded["slang-build"] != first
    assert upgraded["slangc"] != installed["slangc"]
    assert upgraded == rebuild("--builder", driver=driver)
    assert upgraded == rebuild(driver=compiler)
    runtime.write_bytes(original)
    assert rebuild("--builder", driver=driver) == installed
    # Fail at the last stage, after compiling the replacement compiler.
    final_manifest = work / "tools/walk-refine.sources"
    final_manifest.write_bytes(b"missing.s\n!\n")
    assert rebuild("--plain", fail=True) == installed
    assert rebuild("--builder", driver=driver, fail=True) == installed
    print("Builder-only upgrades, changed emitter convergence and failed last stage passed")
    print("Default scoped install, single-pass upgrade and failed installation preservation passed")
    # Exhaust every byte value, especially 100 through 109 and
    # 200 through 209, where the middle digit must remain a zero.
    (work / "bytes.s").write_bytes(bytes(range(256)))
    prefix = b"@core/src/bend/vocabulary.txt\n"
    end = b"!assemble."
    table = execute(package, prefix + end)
    rows = b"".join(b" ".join(str(i).encode() for i in range(start, start + 32))
                    + b" fileBytes l\n" for start in range(0, 256, 32))
    for builder_image in (package, scoped_builder):
        packed = execute(builder_image, prefix + b"+bytes.s\n" + end)
        assert packed == table.removesuffix(b"assemble.\n") + rows + b"assemble.\n"
        libraries = b"tools/core-prelude.s\n+bytes.s\n"
        assert execute(builder_image, libraries + end) == prelude + rows + b"assemble.\n"
    for bad in [libraries + prefix + end, libraries + b"!", libraries + b"bytes.s\n" + end,
                b"+bytes.s\n" + end, prefix + b"+bytes.s\n" * 3 + end, b"", b"!", b"!assemble.", manifests[1].replace(b"!checkGraph.", b"!"),
                manifests[2].replace(b"!", b"!call."), b"missing.s", manifests[0] + b"extra.s",
                manifests[1].split(b"!")[0], manifests[1].replace(b"@", b"@missing/")]:
        execute(package, bad, fail=True)
        execute(direct, bad, fail=True)
    group = work / "tools/reader.parts"
    original = group.read_bytes()
    for invalid in [b"", b"missing.s", b"&tools/reader.parts", b"!", b"@tools/reader.parts"]:
        group.write_bytes(invalid)
        execute(package, manifests[0], fail=True)
        execute(direct, manifests[0], fail=True)
    group.write_bytes(original)
    vocab = work / "core/src/bend/vocabulary.txt"
    vocab.write_bytes(vocab.read_bytes().replace(b"byte_load", b"typo", 1))
    execute(package, manifests[0], fail=True)
    execute(direct, manifests[0], fail=True)
    print("Two matching rebuilds, compiled output and package diagnostics passed")
