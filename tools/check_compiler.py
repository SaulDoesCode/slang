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
    return p.stdout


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

    for raw in [b"{", b"missing.", b"2147483648 >", b" " * 524289,
                b"{\x80}", b"{\xc0\x81}", b"{\xed\xa0\x80}", b"{\xf4\x90\x80\x80}", b"\xe1"]:
        execute(compiler, raw, 2)
    install(app, execute(compiler, b"row byte_stdin row byte_stdout"))
    for raw in [b"", bytes(range(256)) * 2048]:
        assert execute(app, raw) == raw
    execute(app, b"x" * 524289, 2)
    install(app, execute(compiler, b"line <_ {~line~} numbers /l row byte_stdin row byte_stdout"))
    assert execute(app, b"7 8\n\x00\xff") == b"\x00\xff"
    for invalid in [b"-1", b"256"]:
        install(app, execute(compiler, b"7 " + invalid + b" row l row byte_stdout"))
        execute(app, b"", 2)

    print("Two byte-identical rebuilds, CLI agreement, UTF-8 and binary I/O passed")
    for label, raw in [("refiner", refiner), ("compiler", source)]:
        expected = execute(compiler, raw)
        times = []
        for _ in range(11):
            start = perf_counter()
            output = execute(compiler, raw)
            times.append((perf_counter() - start) * 1000)
            assert output == expected
        print(f"{label} source to ELF including launch and pipes: {median(times):.3f} ms")
