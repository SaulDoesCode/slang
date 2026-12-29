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


with TemporaryDirectory() as tmp:
    work = Path(tmp)
    manifests = [(root / "tools" / (name + ".sources")).read_bytes()
                 for name in ("compiler", "imports")]
    for manifest in manifests:
        for line in manifest.decode().splitlines():
            if line.startswith("!"):
                continue
            part = Path(line.lstrip("@+"))
            assert part.suffix in (".s", ".txt")
            (work / part.parent).mkdir(parents=True, exist_ok=True)
            copyfile(root / part, work / part)
    compiler = install("seed", seed.read_bytes())
    builder = (root / "tools/package.s").read_bytes()
    copyfile(root / "examples/table.s", work / "table.s")
    program = (root / "examples/scoped.s").read_bytes()
    previous = None
    # An older emitter can generate different code on the first pass.
    # Allow one bootstrap pass, then require two identical rebuilds.
    matching = "--match-seed" in sys.argv
    for generation in range(3 if matching else 4):
        start = perf_counter()
        package = install("package", execute(compiler, builder))
        source, checker = (execute(package, data) for data in manifests)
        compiler = install("slangc", execute(compiler, source))
        graph = install("check-imports", execute(compiler, checker))
        elapsed = 1000 * (perf_counter() - start)
        assert execute(graph, b"table.s\n").split() == [b"1", b"modules", b"checked"]
        app = install("app", execute(compiler, program))
        output = execute(app, b"")
        assert b"Name" in output
        state = (source, checker, package.read_bytes(), compiler.read_bytes(),
                 graph.read_bytes(), app.read_bytes(), output)
        if previous is not None and (matching or generation >= 2):
            assert state == previous
        previous = state
        print(f"Rebuilt package, compiler and checker {generation+1} in {elapsed:.3f} ms")
    if matching:
        assert compiler.read_bytes() == seed.read_bytes()
        assert source == seed.with_suffix(".s").read_bytes()
    for bad in [b"", b"!assemble.", b"missing.s", manifests[0] + b"extra.s",
                manifests[1].split(b"!")[0], manifests[1].replace(b"@", b"@missing/")]:
        execute(package, bad, fail=True)
    vocab = work / "core/src/bend/vocabulary.txt"
    vocab.write_bytes(vocab.read_bytes().replace(b"byte_load", b"typo", 1))
    execute(package, manifests[0], fail=True)
    print("Two matching rebuilds, compiled output and package diagnostics passed")
