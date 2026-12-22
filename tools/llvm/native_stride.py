"""Build the live mask-to-stride part of walk.s as freestanding Linux ELFs."""
import os
from pathlib import Path
from subprocess import check_output, run

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "target/native-stride"
S3 = Path(os.getenv("S3", ROOT / "target/debug/s3")).resolve()
WALK = ROOT / "core/src/bend/walk.s"


def build(width):
    # Keep the stage's actual calculation and print. Only the first two
    # protocol lines are known when compiling this specialization.
    stage = WALK.read_text()
    choose = stage.index("{ 1 scale# links~")
    mask = stage.index("mask <_", choose)
    end = stage.index("stride~ >", mask) + len("stride~ >")
    source = OUT / f"stride-{width}.s"
    source.write_text(f"{{unit}} alphabet@ {width} links#\n"
                      + stage[choose:stage.index("{ mask <_", choose)]
                      + stage[mask:end] + "\n")
    image = source.with_suffix("")
    env = dict(os.environ, PATH="")
    run([S3, "standalone", source, "-o", image], env=env, check=True)
    if stages := os.getenv("WALK_STAGES"):
        staged = image.with_suffix(".staged")
        run([S3, "standalone", "--stages", stages, source, "-o", staged],
            env=env, check=True)
        assert image.read_bytes() == staged.read_bytes()
    assert (OUT / "fields.bin").read_bytes() in image.read_bytes()
    boundary = (32768 + width - 1) // width
    for n in [1, boundary - 1, boundary, boundary + 1, 32768]:
        line = b"0 1 " * (n // 2) + b"0 " * (n % 2) + b"\n"
        full = check_output([S3, "run", WALK], input=f"unit\n{width}\n".encode() + line)
        native = check_output([image], input=line, env=env)
        expected = b"\n " + full.split()[0]
        assert native == expected, (width, n, native, expected)
    print(f"{image.name}  {image.stat().st_size} bytes  5 masks matched walk.s")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    run(["as", "--64", ROOT / "tools/llvm/fields.S", "-o", OUT / "fields.o"], check=True)
    run(["objcopy", "-O", "binary", "-j", ".text", OUT / "fields.o", OUT / "fields.bin"],
        check=True)
    for width in (3, 32, 127, 256):
        build(width)
