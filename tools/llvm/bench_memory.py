"""Measure each bootstrap process separately on Linux. Set S3 to compare builds."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]


def measure(label, *args):
    start = time.monotonic()
    with subprocess.Popen(args, cwd=ROOT) as process:
        _, status, usage = os.wait4(process.pid, 0)
        process.returncode = os.waitstatus_to_exitcode(status)
        if process.returncode:
            raise subprocess.CalledProcessError(process.returncode, args)
    elapsed = time.monotonic() - start
    print(f"{label}: {usage.ru_maxrss / 1024:.1f} MiB peak RSS, {elapsed:.2f} s", flush=True)


if __name__ == "__main__":
    if not sys.platform.startswith("linux"):
        sys.exit("This benchmark expects Linux wait4 RSS units.")
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp) / "assembler.rs"
        measure("Slang", os.environ.get("S3", ROOT / "target/release/s3"),
                "native", "--strict", "core/src/bend/elf.s", "-o", source)
        measure("rustc", os.environ.get("RUSTC", "rustc"), "--edition=2021",
                "-Cpanic=abort", "-Ccodegen-units=1", source, "-o", Path(tmp) / "elf")
