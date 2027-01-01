"""Compare the embedded library and standalone filter with an independent Bayer tile."""
from pathlib import Path
from subprocess import check_output, run
from tempfile import TemporaryDirectory
import argparse

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("compiler", type=Path)
parser.add_argument("--cli", type=Path, default=root / "target/release/s3")
args = parser.parse_args()

tile = [[0]]
for _ in range(3):
    tile = [[4 * rank + offset for offset in pair for rank in row]
            for pair in ((0, 2), (3, 1)) for row in tile]


def sample(value, x, y, step):
    value = min(255, max(0, value))
    if step <= 1 or 255 % step:
        return value
    low, fraction = divmod(value, step)
    return step * (low + (fraction / step > (tile[y % 8][x % 8] + 0.5) / 64))


def compile_slang(source, app):
    image = check_output([args.compiler.resolve()], cwd=root / "core", input=source, timeout=10)
    assert image.startswith(b"\x7fELF")
    app.write_bytes(image)
    app.chmod(0o700)


with TemporaryDirectory() as folder:
    work = Path(folder)
    app = work / "screen"
    query = work / "color.s"
    query.write_text("""std/core.s. std/dither.s.
x <_ y <_ spacing <_
x~ y~ bayer8 >
99 128 x~ y~ spacing~ dither8 >
128 190 24 x~ y~ spacing~ ditherrgb blue@ green@ red@
red~ green~ > blue~ >
""")
    compile_slang(query.read_bytes(), app)
    for x, y, step in [(-1, -9, 255), (0, 0, 85), (13, 4, 51), (8, 5, 17),
                       (2, 6, 0), (7, 1, 7), (3, 2, 255)]:
        data = f"{x}\n{y}\n{step}\n".encode()
        expected = [tile[y % 8][x % 8], 99, sample(128, x, y, step)]
        expected.extend(sample(v, x, y, step) for v in (128, 190, 24))
        for cmd in ([args.cli.resolve(), "run", query], [app]):
            out = check_output(cmd, input=data, cwd=work, timeout=5)
            assert list(map(int, out.split())) == expected, (cmd, data, out, expected)

    compile_slang((root / "examples/dither.s").read_bytes(), app)
    patches = b"".join(bytes([value]) * 64 for value in range(256))
    for step in (1, 3, 5, 15, 17, 51, 85, 255):
        data = f"8\n{step}\n".encode() + patches
        expected = bytes(sample(v, i % 8, i // 8, step) for i, v in enumerate(patches))
        assert check_output([app], input=data, timeout=5) == expected, step
    for raw in (b"", bytes(range(256)) * 32):
        expected = bytes(sample(v, i % 13, i // 13, 85) for i, v in enumerate(raw))
        assert check_output([app], input=b"13\n85\n" + raw, timeout=5) == expected
    bad = run([app], input=b"0\n85\nabc", capture_output=True, timeout=5)
    assert bad.returncode and not bad.stdout
print("Embedded and freestanding color, 131072 tile samples and partial rows passed")
