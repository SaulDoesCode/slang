"""Check the embedded Slang library against independent pixel and PCM calculations."""
from argparse import ArgumentParser
from math import floor, sqrt
from pathlib import Path
from struct import unpack
from subprocess import run
from tempfile import TemporaryDirectory
from wave import open as open_wave


def linear(byte):
    c = byte / 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def display(c):
    encoded = 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return floor(encoded * 255 + 0.5)


def pixels():
    bg = list(map(linear, [12, 21, 35]))
    fg = list(map(linear, [232, 158, 62]))
    for row in range(64):
        for col in range(64):
            x, y = abs(col - 31.5), abs(row - 31.5)
            ring = abs(sqrt(x*x + y*y) - 23) - 1
            diamond = (x + y - 14) / sqrt(2)
            t = max(0, min(1, 0.5 - min(ring, diamond)))
            for a, b in zip(bg, fg):
                yield display(a + (b - a) * t)


def voice(i, note, start, gate, decay, sustain, release):
    t = i - start
    if t < 0 or t >= gate + release:
        return 0
    if t < 48:
        level = t / 48
    elif t < 48 + decay:
        level = 1 - (1 - sustain) * (t - 48) / decay
    elif t < gate:
        level = sustain
    else:
        level = sustain * (gate + release - t) / release
    phase = (i * 440 * 2 ** ((note - 69) / 12) / 16000) % 1
    return level * (1 - 4 * abs(phase - 0.5))


def sample(i):
    a = voice(i, 76, 0, 1200, 700, 0.6, 2400)
    b = voice(i, 83, 1200, 900, 500, 0.5, 2700)
    return floor(32768 * 0.35 * (a + b) + 0.5)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("s3", type=Path)
    cli = parser.parse_args().s3.resolve()
    src = Path(__file__).resolve().parents[1] / "examples/beacon.s"
    with TemporaryDirectory() as directory:
        def render():
            run([cli, "run", src], cwd=directory, check=True, capture_output=True)

        render()
        image = Path(directory) / "beacon.ppm"
        audio = Path(directory) / "beacon.wav"
        if image.read_bytes() != b"P6\n64 64\n255\n" + bytes(pixels()):
            raise ValueError("unexpected header or RGB pixels")
        with open_wave(str(audio), "rb") as wav:
            if wav.getparams()[:4] != (1, 2, 16000, 4800):
                raise ValueError(wav.getparams())
            samples = unpack("<4800h", wav.readframes(4800))
            for i, actual in enumerate(samples):
                if abs(actual - sample(i)) > 1:
                    raise ValueError((i, actual, sample(i)))
        for path in (image, audio):
            path.write_bytes(b"existing file")
        render()
        if any(path.read_bytes() != b"existing file" for path in (image, audio)):
            raise ValueError("replaced an existing output")
        print("4096 pixels, 4800 samples and exclusive creation passed")


if __name__ == "__main__":
    main()
