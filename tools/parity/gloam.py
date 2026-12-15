"""Build the actual Gloam suspicion map and link a warm Rust comparison."""
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
out = root / "target/gloam"
out.mkdir(exist_ok=True)
ir = out / "alert.ll"
obj = out / "alert.o"
binary = out / "compare-alert"
for cmd in [
    ["target/release/s3", "llvm", "--strict", "examples/gloam-alert.s", "-o", ir],
    [sys.executable, "cli/src/llvm.py", ir, obj],
    ["rustc", "--edition=2021", "-O", "-Ctarget-cpu=native", f"-Clink-arg={obj}",
     "tools/parity/gloam.rs", "-o", binary],
    [binary],
]:
    subprocess.run(cmd, cwd=root, check=True)
