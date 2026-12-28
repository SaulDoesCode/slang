"""Compare prepared matrices with streaming matches on alternating pattern sets."""
import os
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory

cli = Path(os.environ.get("S3", "target/release/s3")).resolve()
patterns = [[bytes([prefix, i, 0xAB, 0xFF]) for i in range(4)] for prefix in [0xAA, 0xBB]]
rows = 8
repeats = 5


def program(late):
    source = ["std/flatsearch.s. std/sys.s. flatdbshared"]
    block = b"".join(sum(patterns, []))
    expected = []
    data = []
    for row in range(rows):
        padding = bytes(8192 + row)
        value = padding + block if late else block + padding
        data.append(value)
        source.append(f"{{{row:04x}}} {{{value.hex()}}} flatputb")
    source += [
        "{ {} flatsearchb",
        "  {flathitb offset@ pattern@ key@}",
        "  {{~key~} {~pattern~} {~offset~} results l} while } collect$",
    ]
    for i, needles in enumerate(patterns):
        source.append(" ".join("{" + n.hex() + "}" for n in needles) + f" set{i} l")
        source.append("{ flatsearchnew")
        source += ["  {" + n.hex() + "} flatpatternb" for n in needles]
        source.append(f"}} build{i}$")
        source.append(f"{{ {{}} set{i} flatmatrixb }} matrix{i}$")
        for row, value in enumerate(data):
            for pattern, needle in enumerate(needles):
                at = value.index(needle)
                assert value.find(needle, at + 1) < 0
                expected.extend([f"{row:04x}", str(pattern), str(at)])
    # Both APIs see exactly one match for every row/pattern pair.
    # Validate the keys and offsets before timing the complete operations.
    source += ["results l- build0. collect. build1. collect. results spill >"]
    for i in range(2):
        source.append(f"matrix{i}.")
        for row in range(rows):
            for pattern in range(len(patterns[i])):
                source.append(f"{row} flatrowkey {pattern} {row} {pattern} flatoffset >")
    source += ["{ results l- build0. collect. build1. collect. } stream$",
               "{ matrix0. matrix1. } matrix$",
               "{ results l- collect. collect. } warm$",
               "stream. matrix. warm."]
    order = []
    for trial in range(9):
        for word in (["stream", "matrix", "warm"] if trial % 2 else ["warm", "matrix", "stream"]):
            source.append(f"monoms start@ {repeats} {word} &&& monoms start~ sub >")
            order.append(word)
    return "\n".join(source), expected * 2, order


with TemporaryDirectory() as tmp:
    path = Path(tmp) / "alternating.s"
    for late in [False, True]:
        text, expected, order = program(late)
        path.write_text(text)
        output = check_output([cli, "run", path], cwd=tmp, timeout=90).decode().split()
        assert output[:len(expected)] == expected, (output[:15], expected[:15])
        times = list(map(int, output[len(expected):]))
        assert len(times) == len(order)
        for name in ["matrix", "stream", "warm"]:
            values = [t / (2 * repeats) for t, word in zip(times, order) if word == name]
            print("late" if late else "early", name, f"{median(values):.3f} ms per query")
