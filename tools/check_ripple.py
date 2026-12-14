"""Check all Echo Court opacity tables against exact integer arithmetic."""
from pathlib import Path
import tempfile

from differential import ROOT, build, observe

with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
    source = Path(tmp) / "echo-ripple.s"
    source.write_bytes((ROOT / "examples" / source.name).read_bytes())
    for backend in ("machine", "page", "native", "llvm"):
        command = build(backend, source, kernels=1)
        for radius in range(3, 30, 2):
            expected = [max(0, 248 - 5 * abs(d - radius * radius)) for d in range(2049)]
            result = observe(command, [str(radius)])
            if result["status"] or result["stderr"] or result["stdout"].split() != list(map(str, expected)):
                raise SystemExit(f"Wrong {backend} ripple at radius {radius}")
        print(backend, "matched all 14 ripple tables")
