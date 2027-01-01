"""Compare counted integer programs through the installed compiler and both CLI routes."""
import os
import sys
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


def compare(source, counts=(0,), hosted=False, data=b""):
    program.write_text(source)
    compile_source(source)
    if hosted:
        assert b"INTERP" not in check_output(["readelf", "-l", app])
        check_call([cli, "standalone", "--stages", compiler.parent, "--loops",
                    program, "-o", staged], cwd=root / "core", timeout=10)
        assert staged.read_bytes() == app.read_bytes()
        check_call([cli, "standalone", program, "-o", older], cwd=root, timeout=15)
    for count in counts:
        args = ["item"] * count
        expected = check_output([cli, "run", program, *args], input=data, cwd=work, timeout=10)
        for exe in ([app, older] if hosted else [app]):
            actual = check_output([exe, *args], input=data, cwd=work, env=isolated, timeout=10)
            assert actual == expected, (source, count, exe, expected, actual)


with TemporaryDirectory() as temp:
    work = Path(temp)
    program, app, staged, older = (work / name for name in ("test.s", "app", "staged", "older"))
    counts = (0, 1, 2, 3, 4, 7, 19, 100)
    for name in ("sum", "score", "pair", "snapshot", "loop"):
        compare((root / f"examples/standalone-{name}.s").read_text(), counts, hosted=True)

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
