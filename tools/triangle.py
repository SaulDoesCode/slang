"""Check the s oscillator sample by sample, then write one second of mono PCM."""
from pathlib import Path
import os
import struct
import subprocess
import wave

root = Path(__file__).resolve().parents[1]
ext = ".exe" if os.name == "nt" else ""
s3 = root / "target" / "release" / ("s3" + ext)
source = root / "examples" / "triangle.s"
out = root / "target" / "triangle"
out.mkdir(parents=True, exist_ok=True)
binary = out / ("tone" + ext)
machine = subprocess.check_output([s3, "run", source], cwd=root)
build = subprocess.run([s3, "native", source, "-o", binary], cwd=root,
                       stderr=subprocess.PIPE, text=True)
if build.returncode or "built with the machine" in build.stderr:
    raise SystemExit(build.stderr)
if subprocess.check_output([binary], cwd=root) != machine:
    raise SystemExit("Native samples differ from the machine")

samples = list(map(float, machine.split()))
rate = 48000
if len(samples) != rate:
    raise SystemExit(f"Expected {rate} samples, got {len(samples)}")
pcm = bytearray()
for i, value in enumerate(samples):
    distance = min(i % 128, 128 - i % 128)
    expected = (32 - distance) * min(i, rate - 1 - i, 256) / 16384
    if value != expected:
        raise SystemExit(f"Sample {i} has value {value}, expected {expected}")
    pcm.extend(struct.pack("<h", round(value * 32767)))

path = out / "triangle.wav"
with wave.open(str(path), "wb") as audio:
    audio.setparams((1, 2, rate, 0, "NONE", "NONE"))
    audio.writeframes(pcm)
print(f"{rate} samples matched. Wrote {path}")
