"""Link Gloam's live numeric maps to a warm Rust comparison."""
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parents[2]
out = root / "target/gloam"
out.mkdir(exist_ok=True)
binary = out / "compare-gloam"


def run(*args):
    subprocess.run(args, cwd=root, check=True)


objects = []
for name in ("alert", "path", "route"):
    ir = out / f"{name}.ll"
    obj = out / f"{name}.o"
    run("target/release/s3", "llvm", "--strict", f"examples/gloam-{name}.s", "-o", ir)
    # Each single-map module starts at index zero. Give the symbols distinct names.
    ir.write_text(ir.read_text().replace("@s3_map_0(", f"@guard_{name}("))
    run(sys.executable, "cli/src/llvm.py", ir, obj)
    objects.append(f"-Clink-arg={obj}")
run("rustc", "--edition=2021", "-O", "-Ctarget-cpu=native", *objects,
    "tools/parity/gloam.rs", "-o", binary)
run(binary)
