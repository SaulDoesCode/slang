"""Check the complete freestanding unit response and staged compilation."""
import os
from pathlib import Path
from subprocess import check_output, run
from tempfile import TemporaryDirectory

from walk_bytes import assemble

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "target/native-unit"
S3 = Path(os.getenv("S3", ROOT / "target/release/s3")).resolve()
WALK = ROOT / "core/src/bend/walk.s"
EMPTY = dict(os.environ, PATH="")


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    run([S3, "stages", "--unit", "-o", OUT], check=True, env=EMPTY)
    stage = OUT / "walk-unit"
    binary = stage.read_bytes()
    for name in ("fields", "unit_cells"):
        assert assemble(name, False) in binary

    cases = cells = 0
    for width in range(1, 257):
        cutoff = (32768 + width - 1) // width
        sizes = {1, 9, cutoff, min(32768, cutoff + 1)}
        for n in sorted(sizes):
            mask = (b"1 0 0 1 0 1 1 " * ((n + 6) // 7))[:2*n-1]
            data = f"unit\n{width}\n".encode() + mask + b"\n"
            actual = check_output([stage], input=data, env=EMPTY)
            scale = width if n <= cutoff else 1
            expected = bytearray(f"\n {0 if n <= cutoff else width}".encode())
            for i, flag in enumerate(mask[::2]):
                bits = i * scale + ((flag - 48) << 15)
                expected.extend(b"\n " + bits.to_bytes(2, "little").hex().encode())
            assert actual == expected, (width, n)
            if n == 9 or width in (1, 2, 3, 32, 127, 255, 256):
                assert actual == check_output([S3, "run", WALK], input=data), (width, n)
                cases += 1
            cells += n
    bad = [b"weighted\n2\n0", b"unit\n0\n1", b"unit\n257\n0", b"unit\n2\n",
           b"unit\n1\n1 2", b"unit\n1\n11", b"unit\n1\n0 \xff", b"unit\n2\n" + b"1 " * 32769]
    for data in bad:
        result = run([stage], input=data, capture_output=True, env=EMPTY)
        assert result.returncode == 2 and not result.stdout
    data = b"unit\r\n+00032\r\n" + b" " * 4082 + "1\u20090\t1".encode()
    assert check_output([stage], input=data, env=EMPTY) == check_output([S3, "run", WALK], input=data)
    print(f"{len(binary)} bytes, {cells} cells, {cases+1} full comparisons, {len(bad)} rejected")

    if directory := os.getenv("WALK_STAGES"):
        compare_staged(stage, directory, "byte-count", b"\n 2")


def compare_staged(stage, directory, name, expected):
    source = ROOT / f"examples/{name}.s"

    def build(image, *args):
        run([S3, "standalone", *args, source, "-o", image], check=True, env=EMPTY)
        return image.read_bytes()
    seed = build(OUT / (name + "-seed"))
    with TemporaryDirectory(dir=OUT) as tmp:
        stages = Path(tmp)
        for tool in ("scan", "elf", "walk", "walk-plan", "walk-refine", "walk-unit", "walk-weighted"):
            if tool == stage.name or not (Path(directory) / tool).is_file():
                continue
            (stages / tool).symlink_to(Path(directory).resolve() / tool)
        # Require a real call through the compiler, even if both paths
        # happen to produce identical images without the new stage.
        (stages / "native").symlink_to(stage)
        probe = stages / stage.name
        probe.write_text('#!/bin/sh\ncd "${0%/*}" || exit 1\n: >called\nexec ./native\n')
        probe.chmod(0o755)
        assert seed == build(OUT / (name + "-staged"), "--stages", stages)
        assert (stages / "called").exists()
    image = OUT / (name + "-staged")
    assert check_output([image], input=b"6162616261\n", env=EMPTY) == expected
    print(f"{name}.s seed and staged images identical, output {expected.split()}")


if __name__ == "__main__":
    main()
