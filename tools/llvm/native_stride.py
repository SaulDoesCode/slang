"""Build the live mask-to-stride part of walk.s as freestanding Linux ELFs."""
import os
from pathlib import Path
from subprocess import check_output, run

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "target/native-stride"
S3 = Path(os.getenv("S3", ROOT / "target/debug/s3")).resolve()
WALK = ROOT / "core/src/bend/walk.s"


WIDTHS = (3, 32, 127, 256)


def build():
    # Select exact header spellings at runtime. Reuse the stage's
    # calculation verbatim. Unknown protocol values exit before output.
    stage = WALK.read_text()
    choose = stage.index("{ 1 scale# links~")
    mask = stage.index("{~mask~} stops /l", choose)
    end = stage.index("stride~ >", mask) + len("stride~ >")
    source = OUT / "stride-live.s"
    dispatch = "".join(
        f"{{~width~}} {{{width}}} = {width} links#? //\n" for width in WIDTHS
    )
    source.write_text(
        "alphabet <_ width <_ mask <_\n"
        + stage[choose:stage.index("{ mask <_", choose)]
        + "0 links#\n" + dispatch
        + "links~ 0 == 2 <--? //\n"
        + "{~alphabet~} unit = {~alphabet~} weighted =! 2 <--! //\n"
        + stage[mask:end] + "\n"
    )
    image = source.with_suffix("")
    env = dict(os.environ, PATH="")
    run([S3, "standalone", source, "-o", image], env=env, check=True)
    if stages := os.getenv("WALK_STAGES"):
        staged = image.with_suffix(".staged")
        run([S3, "standalone", "--stages", stages, source, "-o", staged],
            env=env, check=True)
        assert image.read_bytes() == staged.read_bytes()
    assert (OUT / "fields.bin").read_bytes() in image.read_bytes()
    for bad in [b"unit\n17\n0\n", b"unknown\n32\n1\n"]:
        result = run([image], input=bad, capture_output=True, env=env)
        assert result.returncode == 2 and not result.stdout
    for width in WIDTHS:
        boundary = (32768 + width - 1) // width
        for n in [1, boundary - 1, boundary, boundary + 1, 32768]:
            line = b"0 1 " * (n // 2) + b"0 " * (n % 2) + b"\n"
            for mode in ("unit", "weighted"):
                data = f"{mode}\n{width}\n".encode() + line
                weights = (b"0 " * n + b"\n") * 2 if mode == "weighted" else b""
                full = check_output([S3, "run", WALK], input=data + weights)
                native = check_output([image], input=data, env=env)
                expected = b"\n " + full.split()[0]
                assert native == expected, (mode, width, n, native, expected)
    print(f"{image.name}  {image.stat().st_size} bytes  40 cases matched walk.s")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    run(["as", "--64", ROOT / "tools/llvm/fields.S", "-o", OUT / "fields.o"], check=True)
    run(["objcopy", "-O", "binary", "-j", ".text", OUT / "fields.o", OUT / "fields.bin"],
        check=True)
    build()
