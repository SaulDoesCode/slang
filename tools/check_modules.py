"""Run scoped file imports through the release CLI with only the embedded library."""
import os
from pathlib import Path
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
s3 = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
heading = ["----------", "Name   Qty", "----------"]

with TemporaryDirectory() as folder:
    here = Path(folder)
    (here / "table.s").write_text((root / "examples/table.s").read_text())
    (here / "bad.s").write_text("{rule rule} exports <-! {unexpected} >")

    def check(program, lines):
        source = here / "scope.s"
        source.write_text(program)
        actual = check_output([s3, "run", source], cwd=here).decode()
        assert actual == "".join("\n " + line for line in lines), (program, actual)

    check((root / "examples/scoped.s").read_text(),
          [*heading, "outer rule", "----------", *heading, "outer rule", "outer border"])
    check("std/modules.s. {table.s} {rule} {{table.s} {heading} {heading.} using rule.} using",
          [*heading, "----------"])
    check("std/modules.s. sentinel {table.s} {heading} {heading..} using >", [*heading, "sentinel"])
    check("std/modules.s. {border} table.s.. >!", ["unknown export"])
    for path, names, error in [
        ("bad.s", "rule", "duplicate module name"),
        ("table.s", "rule rule", "duplicate module name"),
        ("table.s", "rule border", "unknown export"),
        ("table.s", "head", "unknown export"),
        ("table.s", "", "empty module list"),
        ("table.s", "rule$", "invalid module name"),
        ("table.s.. > ", "rule", "invalid module name"),
    ]:
        check(f"std/modules.s. sentinel {{{path}}} {{{names}}} {{ {{unexpected}} > }} using >!",
              ["sentinel " + error])
    (here / "quiet.s").write_text("{emit} {drop {called} >} module")
    check("std/modules.s. {quiet.s} {emit} {{unused} >} using", ["unused"])
    check("std/modules.s. {quiet.s} {emit} {emit. emit.} using", ["called", "called"])
    check("std/modules.s. {quiet.s} {other} {emit.} using >!", ["unknown export"])
    print("Scoped imports, nested calls, isolation and module diagnostics passed")


    # The scanner may inspect a literal declaration, never run the
    # module or its selected implementation to discover exports.
    stages = here / "compiler"
    check_call([s3, "stages", "--compiler", "-o", stages])
    check_call(["sh", root / "tools/build-import-check.sh", stages])
    checker = stages / "check-imports"
    assert b"INTERP" not in check_output(["readelf", "-l", checker])

    def inspect(body, diagnostic=None):
        (here / "root.s").write_text(body)
        result = run([s3, "run", root / "tools/check-imports.s", "root.s"],
                     cwd=here, capture_output=True, timeout=5)
        assert result.returncode == (2 if diagnostic else 0), result
        assert (diagnostic or "modules checked") in result.stdout.decode(), result
        assert not (here / "executed").exists()
        direct = run([checker], input=b"root.s\n", cwd=here, capture_output=True,
                     env={"PATH": ""}, timeout=5)
        assert direct.returncode == result.returncode, (body, direct)
        assert (diagnostic or "modules checked") in direct.stdout.decode(), direct
        if not diagnostic:
            assert direct.stdout.split() == result.stdout.split(), (direct, result)
        assert not (here / "executed").exists()

    leaf = "{emit} { {executed} {unexpected} w } module"
    (here / "leaf.s").write_text(leaf)
    # Exercise both ends of each accepted character range in the
    # shared import reader. UTF-8 in the implementation stays inert.
    (here / "AZ_09-az.s").write_text("{AZ_09az} {{λ 🗺} >} module")
    inspect("{one} {{./AZ_09-az.s} {AZ_09az} {} using} module")
    (here / "pair.s").write_text("{both} {{leaf.s} {emit} {emit.} using} module")
    inspect("{one} {{pair.s} {both} {{leaf.s} {emit} {emit.} using} using} module")
    inspect("{one} {{leaf.s} {missing} {emit.} using {leaf.s} {emit} {} using} module",
            "unknown export")
    inspect("{one} {{leaf.s} {emit} {} using {./leaf.s} {missing} {} using} module",
            "unknown export")
    inspect("{one} {{leaf.s} {emit} {{root.s} {one} {} using} using} module", "cyclic import")
    inspect("{one} {{leaf.s} {emit emit} {} using} module", "duplicate module name")
    inspect("{one one} {} module", "duplicate module name")
    inspect("{one} {{root.s} {one} {one.} using} module", "cyclic import")
    (here / "loop.s").write_text("{two} {{./root.s} {one} {} using} module")
    inspect("{one} {{loop.s} {two} {} using} module", "cyclic import")
    inspect("{one} {path~ {emit} {} using} module", "expected literal import")
    inspect("{one} { {using} > } module")
    inspect(leaf + " {executed} {bad} w", "expected literal module declaration")
    inspect("{executed} {bad} w " + leaf, "expected literal module declaration")
    # Resuming after a nested body must restore both the caller's
    # cursor and its token limit, including a later invalid selection.
    nested = "{pair.s} {both} {{leaf.s} {emit} {} using} using"
    inspect("{one} {" + nested + " {pair.s} {both} {} using} module")
    inspect("{one} {" + nested + " {leaf.s} {missing} {} using} module", "unknown export")
    # Each uncached edge saves its continuation and the using body.
    # The graph checker holds 64 such frames.
    for depth in (32, 33):
        (here / f"node{depth}.s").write_text("{item} {} module")
        for index in reversed(range(depth)):
            (here / f"node{index}.s").write_text(
                "{item} {{node" + str(index + 1) + ".s} {item} {} using} module")
        direct = run([checker], input=b"node0.s", cwd=here, capture_output=True,
                     env={"PATH": ""}, timeout=5)
        if depth == 32:
            assert direct.returncode == 0 and direct.stdout.split() == [b"33", b"modules", b"checked"], direct
        else:
            assert direct.returncode == 2 and b"expected literal import" in direct.stdout, direct
    print("Literal graph, restored continuations, depth limit, cycles and inert declarations passed")

    def compiled(program, dependency, inputs):
        source = here / "program.s"
        source.write_text(program)
        reference = [check_output([s3, "run", source, *args], cwd=here) for args in inputs]
        elf, native, code = (here / name for name in ["standalone", "native", "reader.rs"])
        check_call([s3, "standalone", source, "-o", elf], cwd=here)
        check_call([s3, "native", "--strict", source, "-o", code], cwd=here)
        check_call(["rustc", "--edition=2021", "-Awarnings", code, "-o", native])
        for image in [elf, native]:
            for args, expected in zip(inputs, reference):
                assert check_output([image, *args], cwd=here) == expected
        # Standalone embeds the module. Native retains the normal startup
        # dependency check, and a new compiler invocation reads the file again.
        (here / dependency).rename(here / (dependency + ".saved"))
        for args, expected in zip(inputs, reference):
            assert check_output([elf, *args], cwd=here) == expected
        result = run([native], cwd=here, capture_output=True)
        assert result.returncode and dependency.encode() in result.stderr, result.stderr
        result = run([s3, "standalone", source, "-o", elf], cwd=here, capture_output=True)
        assert result.returncode and dependency.encode() in result.stderr, result.stderr

    compiled("std/modules.s. {quiet.s} {emit} {{unused} >} using", "quiet.s", [[]])
    compiled((root / "examples/scoped.s").read_text(), "table.s", [[]])
    (here / "count.s").write_text("{many} exports <-! drop argc~ 1 >> {many} >? // {few} >! //")
    compiled("std/modules.s. {count.s} {many} {many.} using", "count.s", [[], ["x"], ["x", "y"]])
    print("Literal imports retain live arguments, standalone isolation and native file checks")
