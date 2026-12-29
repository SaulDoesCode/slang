"""Rebuild slangc twice without a host compiler or installed stages."""
import os
from pathlib import Path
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
    check_call([cli, "stages", "--compiler", "-o", work])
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
        "{leaf.s} {emit} {{unused} >} using",
        "{pair.s} {twice} {twice.} using {leaf.s} {emit} {emit.} using",
        "{leaf.s} {emit} {{leaf.s} {emit} {emit.} using emit.} using",
        "{ {outer} > } emit$ {leaf.s} {emit} {emit.} using emit.",
        "{choose.s} {second first} {first. second. first.} using",
    ]:
        compare_program(imports(body))
    compare_program(b"{intro} // " + imports("input <_ {num.s} {scale} {scale.} using result~ >"), b"-42\n")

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
    install(app, execute(compiler, b"row byte_stdin row byte_stdout"))
    for raw in [b"", bytes(range(256)) * 2048]:
        assert execute(app, raw) == raw
    execute(app, b"x" * 524289, 2)
    install(app, execute(compiler, b"line <_ {~line~} numbers /l row byte_stdin row byte_stdout"))
    assert execute(app, b"7 8\n\x00\xff") == b"\x00\xff"
    # Open through the freestanding reader while a decimal row still
    # has unread input buffered. A file refill must leave stdin intact.
    (work / "unit.s").write_bytes(bytes(range(256)) * 30)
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
    for label, raw in [("scoped module", scoped), ("refiner", refiner), ("compiler", source)]:
        expected = execute(compiler, raw)
        times = []
        for _ in range(11):
            start = perf_counter()
            output = execute(compiler, raw)
            times.append((perf_counter() - start) * 1000)
            assert output == expected
        print(f"{label} source to ELF including launch and pipes: {median(times):.3f} ms")
