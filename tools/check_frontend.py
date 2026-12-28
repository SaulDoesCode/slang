"""Compare freestanding compiler stages with Slang through the CLI."""
import os
from pathlib import Path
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
