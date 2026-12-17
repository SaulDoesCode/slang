"""Run the local CPU release baseline from the repository's locked sources."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def run(*args):
    print("+", *args, flush=True)
    result = subprocess.run(args, cwd=ROOT)
    if result.returncode:
        raise SystemExit(f"Check failed ({result.returncode}): {args}")


def check(reference):
    # Some native tests return early without the release CLI. Build it first
    # and use the same target directory as the test programs.
    target = ROOT / "target"
    run("cargo", "build", "--workspace", "--locked", "--release", "--target-dir", target)
    if not shutil.which("bend"):
        print("EXCLUDED: external Bend execution (bend absent)", flush=True)
    run("cargo", "test", "--workspace", "--locked", "--release", "--target-dir", target,
        "--", "--test-threads=1")
    for name in ("library", "corpus", "beads", "blodra", "mixture"):
        run("node", f"studio/web/test/{name}.mjs")
    for name in ("datum", "walk"):
        run("node", f"studio/test/{name}.test.mjs")
    run(sys.executable, "tools/check_data.py")
    run(sys.executable, "-B", "tools/check_web.py")
    run(sys.executable, "tools/triangle.py")
    run(sys.executable, "-B", "tools/check_echo.py")
    run(sys.executable, "-B", "tools/check_peers.py")
    run(sys.executable, "-B", "tools/check_court.py")
    run(sys.executable, "-B", "tools/check_ripple.py")
    run("node", "tools/check_pixels.mjs")
    run("node", "tools/check_sprites.mjs")
    run(sys.executable, "-B", "tools/parity/selector_trace.py")
    run(sys.executable, "-B", "tools/test_differential.py")
    run(sys.executable, "-Bu", "tools/differential.py")
    extra = ["--reference", reference] if reference else []
    run(sys.executable, "-u", "tools/llvm/integration.py", *extra)
    print("Local CPU baseline passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, help="prior release s3 binary for LLVM comparisons")
    options = parser.parse_args()
    check(options.reference.resolve() if options.reference else None)
