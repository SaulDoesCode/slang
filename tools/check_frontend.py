"""Compare freestanding compiler stages with Slang through the CLI."""
import os
from pathlib import Path
from shutil import copy2
from statistics import median
from subprocess import check_call, check_output, run
from tempfile import TemporaryDirectory
from time import perf_counter

root = Path(__file__).resolve().parents[1]
cli = Path(os.environ.get("S3", root / "target/release/s3")).resolve()
refiner = root / "examples/standalone-refine.s"


def measure(commands, data, expected):
    samples = [[] for _ in commands]
    for trial in range(9):
        for i in [trial % 2, 1 - trial % 2]:
            start = perf_counter()
            result = check_output(commands[i], input=data, timeout=20)
            samples[i].append(1000 * (perf_counter() - start))
            assert result == expected
    return " / ".join(f"{median(values):.3f} ms" for values in samples)


with TemporaryDirectory() as directory:
    folder = Path(directory)
    # A self-hosted checkout can have newer sources than the CLI seed.
    # Test private copies because the isolation check removes a stage.
    supplied = os.environ.get("LOOP_STAGES")
    if supplied:
        for tool in ("scan", "operands", "loops"):
            copy2(Path(supplied) / tool, folder / tool)
    else:
        check_call([cli, "stages", "--scan", "-o", folder])
    scan = folder / "scan"
    assert "INTERP" not in check_output(["readelf", "-l", scan]).decode()
    commands = [[cli, "run", root / "core/src/bend/scan.s"], [scan]]
    for source, words in [
        ("", []), (" \r\n\t ", []),
        (" pre{α {b c}}next'🎵' ⟨a b⟩~\nend", ["pre{α {b c}}", "next'🎵'", "⟨a b⟩~", "end"]),
        ("{x}{}'x y'z", ["{x}", "{}", "'x y'", "z"]),
        ("a b " * 6000, ["a", "b"] * 6000),
    ]:
        data = (" ".join(map(str, map(ord, source))) + "\n").encode()
        end = 0
        expected = []
        for word in words:
            start = source.index(word, end)
            end = start + len(word)
            expected.append((start, end))
        for cmd in commands:
            rows = check_output(cmd, input=data, timeout=15).splitlines()
            assert [tuple(map(int, row.split())) for row in rows if row] == expected
    for text, error in [("a {", "brace"), ("'abc", "quote"), ("⟨", "angle")]:
        data = (" ".join(map(str, map(ord, text))) + "\n").encode()
        for cmd in commands:
            result = run(cmd, input=data, capture_output=True)
            assert result.returncode == 2 and result.stdout.endswith(("unclosed " + error).encode()), result
    data = (" ".join(map(str, map(ord, refiner.read_text()))) + "\n").encode()
    print("Production scan, interpreter / ELF", measure(commands, data, check_output(commands[0], input=data)))

    program = folder / "pairs.s"
    program.write_text("a <_ b <_ a~ b~ > b~ a~ > -2147483648 2147483647 >")
    image = folder / "pairs"
    check_call([cli, "standalone", "--loops", program, "-o", image])
    for data in [b"-2147483648\n0\n", b"42\n-3\n", b"-19\n-2\n"]:
        assert check_output([image], input=data) == check_output([cli, "run", program], input=data)

    # Both programs must be able to participate in their own rebuild.
    if not supplied:
        check_call([cli, "stages", "--emitter", "-o", folder])
    reader = folder / "operands"
    assert "INTERP" not in check_output(["readelf", "-l", reader]).decode()
    source = folder / "reader.s"
    bend = root / "core/src/bend"

    reader_parts = (root / "tools/reader.parts").read_text().splitlines()
    source.write_bytes((root / "tools/core-prelude.s").read_bytes()
                       + b"".join((root / part).read_bytes() for part in reader_parts)
                       + (bend / "operand-output.s").read_bytes())
    embedded = [cli, "standalone", "--loops"]
    staged = [cli, "standalone", "--stages", folder, "--loops"]
    check_call([*staged, source, "-o", image])
    assert image.read_bytes() == reader.read_bytes()
    emitter = folder / "loops"
    assert "INTERP" not in check_output(["readelf", "-l", emitter]).decode()
    # The combined stage has no runtime dependency on the diagnostic reader.
    reader.unlink()
    if supplied and (Path(supplied) / "slangc").is_file():
        # Recreate the packaged libraries from the actual stage manifest.
        package = folder / "package"
        package.write_bytes(check_output([Path(supplied).resolve() / "slangc"],
                                         input=(root / "tools/package.s").read_bytes()
                                         + (root / "tools/source-output.s").read_bytes()))
        package.chmod(0o700)
        source.write_bytes(check_output([package], cwd=root,
                                        input=(root / "tools/loops.sources").read_bytes()))
    else:
        parts = ["reader", "emitter", "modules", "scopes"]
        pieces = [root / part for group in parts
                  for part in (root / f"tools/{group}.parts").read_text().splitlines()]
        source_text = (root / "tools/core-prelude.s").read_text()
        source_text += "".join(p.read_text() for p in [*pieces, bend / "loops.s"])
        for library, name in (("core", "fileBytes"), ("line", "extras")):
            data = (root / f"core/std/{library}.s").read_bytes()
            for start in range(0, len(data), 32):
                row = " ".join(map(str, data[start:start + 32]))
                source_text += f"{row} {name} l\n"
        source.write_text(source_text + "diagnose.\n")
    check_call([*staged, source, "-o", image])
    assert image.read_bytes() == emitter.read_bytes()

    if not supplied:
        # Both routes resolve core. Reading a working copy of std/line.s
        # additionally requires the installed stage's byte_load instruction.
        path = root / "examples/law-choice.s"
        check_call([*embedded, path, "-o", image])
        boot = image.read_bytes()
        check_call([*staged, path, "-o", image])
        assert boot == image.read_bytes()
        check_call([*staged, root / "examples/list-stats.s", "-o", image], cwd=root / "core")
        check_call([*staged, source, "-o", image])

    # Use only the rebuilt compiler for the next generation and the timed
    # builds. A missing compiler must fail without replacing the output.
    rebuilt = folder / "rebuilt"
    rebuilt.mkdir()
    staged = [cli, "standalone", "--stages", rebuilt, "--loops"]
    missing = run([*staged, source, "-o", image], capture_output=True, timeout=5)
    assert missing.returncode and image.read_bytes() == emitter.read_bytes()
    image.rename(rebuilt / "loops")
    check_call([*staged, source, "-o", image])
    assert image.read_bytes() == emitter.read_bytes()
    print("Two byte-identical compiler generations with only the loops stage installed")
    for text in ["", "'λ ~name~' >", "65 66 67 a l a -1 x [l] x~ >",
                 "a <_ b <_ a~ b~ > b~ a~ > -2147483648 2147483647 >",
                 "{ i~ 3 == <-? // a i~ x [l] i~ a -1 l= x~ > i; go.. } go$ 4 5 a l 0 i# go."]:
        source.write_text(text)
        check_call([*embedded, source, "-o", image])
        seed = image.read_bytes()
        check_call([*staged, source, "-o", image])
        assert image.read_bytes() == seed, text

    check_call([*embedded, refiner, "-o", image])
    expected = image.read_bytes()
    samples = [[], []]
    for trial in range(10):
        for i in [trial % 2, 1 - trial % 2]:
            start = perf_counter()
            check_call([*(embedded, staged)[i], refiner, "-o", image])
            if trial:
                samples[i].append(1000 * (perf_counter() - start))
            assert image.read_bytes() == expected
    print("Identical reader, emitter and refiner. Refiner compilation, embedded / staged",
          " / ".join(f"{median(values):.3f} ms" for values in samples))
    # A program can fit the source tape but exceed the freestanding
    # image tape. A failed stage must never publish a partial executable.
    source.write_text("1 > " * 12000)
    failed = run([*staged, source, "-o", image], capture_output=True, timeout=10)
    assert failed.returncode and image.read_bytes() == expected
    source.write_text("{ ⟨value⟩private 7 value# value~ > } show$ 9 value# show. value~ >")
    check_call([*staged, source, "-o", image])
    assert check_output([image]).split() == [b"7", b"9"]
    expected = image.read_bytes()
    for bad in ["{body", "1 ::private#", "⟨x⟩private", "2147483648 >", "1 2 3 >", "args~ >"]:
        source.write_text(bad)
        for compiler in (embedded, staged):
            status = run([*compiler, source, "-o", image], capture_output=True, timeout=10)
            assert status.returncode != 0 and image.read_bytes() == expected, (bad, status)
