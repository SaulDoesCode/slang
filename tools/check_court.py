"""Compare scheduled Slang ticks, synthesize clips and verify a complete native mix."""
import json
from pathlib import Path
import struct
import subprocess
import tempfile
import wave

from check_echo import inputs, simulate, SOURCE
from differential import ROOT, S3, build

PERIODS = dict(wall=128, right=96, hit=64, miss=256)


def run(*cmd, stdin=b""):
    return subprocess.run(cmd, input=stdin, check=True, cwd=ROOT, stdout=subprocess.PIPE,
                          timeout=180).stdout.decode()


def voice(args):
    shape, period, peak, attack, decay, sustain, release, mode, tap = args

    # Fixed point with 7 fractional bits, including the curved triangle.
    def osc(t):
        saw = 256 * (t % period) // period - 128
        tri = 2 * abs(saw) - 128
        return (tri * 128, saw * 128, 16384 if saw >= 0 else -16384,
                tri * (256 - abs(tri)))[shape]

    for i in range(6144):
        center = osc(i)
        sides = osc(i - tap) + osc(i + tap)
        value = (4 * center, 2 * center + sides, 2 * center - sides)[mode]
        if i < attack:
            gain = i * peak // attack
        elif i < attack + decay:
            gain = (peak * decay - (i - attack) * (peak - sustain)) // decay
        elif i > 6143 - release:
            gain = (6143 - i) * sustain // release
        else:
            gain = sustain
        yield value * gain // 512


def contacts(rows, duo):
    for row in rows:
        fields = row.split()
        tick, x, y, _, _, paddle = map(int, fields[:6])
        if duo and x:
            paddle = int(fields[8])
        offset = abs(y - paddle)
        ids = dict(wall=int(y <= 8), right=2 + int(y <= 8),
                   hit=4 + int(offset > 1), miss=6 + int(offset > 4))
        for event in fields[11 if duo else 8:]:
            if event != "move" and not (duo and event == "right"):
                yield [duo, tick, ids[event]]


def patches(folder, keys, rows):
    lines = run(S3, "run", ROOT / "examples/echo-voices.s").strip().splitlines()
    specs = [line.split() for line in lines if line.split()[0] != "route"]
    events = list(contacts(rows, False))
    expected = events + list(contacts(simulate(keys, 21, keys[::-1]), True))
    if {index for _, _, index in expected} != set(range(8)):
        raise SystemExit("Replay lost patch coverage")
    decoded = run("node", "studio/web/test/voices.mjs", S3,
                  stdin=json.dumps(dict(keys=keys, expected=expected)).encode()).splitlines()
    source = folder / "voice.s"
    source.write_bytes((ROOT / "examples/voice.s").read_bytes())
    builds = [build(name, source) for name in ("machine", "native", "llvm", "page")]
    clips = {}
    for spec, data in zip(specs, decoded, strict=True):
        name, *args = spec
        reference = list(voice(list(map(int, args))))
        if list(map(int, data.split())) != reference:
            raise SystemExit(f"Wrong browser bank: {name}")
        for command in builds:
            actual = list(map(int, run(*command, *args).split()))
            if actual != reference:
                raise SystemExit(f"Wrong voice: {command} {name}")
        clips[name] = reference
    return clips, [(tick, specs[index][0]) for _, tick, index in events]


def check(folder):
    keys = inputs()
    rows = list(simulate(keys))
    payload = json.dumps(dict(keys=keys, rows=rows, paired=list(simulate(keys, 21, keys[::-1])))).encode()
    page = run("node", "studio/web/test/court.mjs", stdin=payload)
    browser = {line.split()[0]: list(map(int, line.split()[1:])) for line in page.splitlines()}
    source = folder / "echo-tone.s"
    source.write_bytes((ROOT / "examples/echo-tone.s").read_bytes())
    builds = [build(name, source) for name in ("machine", "native", "llvm")]
    for name, period in PERIODS.items():
        reference = [(abs(4 * (i % period) - 2 * period) - period)
                     * min(i, (3071 - i) // 32) for i in range(3072)]
        if browser[name] != reference:
            raise SystemExit(f"Wrong page clip: {name}")
        for command in builds:
            actual = list(map(int, run(*command, str(period)).split()))
            if actual != reference:
                raise SystemExit(f"Wrong samples: {command} {name}")

    rows = list(simulate(keys, 21))
    clips, events = patches(folder, keys, rows)
    duration = 800 * len(rows)
    score = [f"length {duration}"]
    for name, clip in clips.items():
        score.append(f"clip {name} " + " ".join(map(str, clip)))
    mix = [0] * duration
    replay = run(S3, "run", SOURCE, " ".join(map(str, keys)), "arcade")
    if [line.strip() for line in replay.strip().splitlines()] != rows:
        raise SystemExit("Unexpected Slang replay")
    for tick, event in events:
        start = (tick - 1) * 800
        score.append(f"at {start} {event}")
        for i, sample in enumerate(clips[event][:duration - start], start):
            mix[i] += sample
    text = folder / "court.score"
    audio = folder / "court.wav"
    text.write_text("\n".join(score) + "\n")
    run(S3, "wav", text, "-o", audio)
    with wave.open(str(audio), "rb") as wav:
        if wav.getparams()[:4] != (1, 2, 48000, duration):
            raise SystemExit("Wrong WAV header")
        expected = struct.pack(f"<{duration}h", *(min(32767, max(-32768, x)) for x in mix))
        if wav.readframes(duration) != expected:
            raise SystemExit("Wrong WAV mix")
    output = ROOT / "target/court"
    output.mkdir(exist_ok=True)
    for file in (audio, text):
        file.replace(output / file.name)
    print("Six frame schedules matched. Four legacy clips and eight voices matched in four runtimes.")
    print(f"Verified {duration} mixed frames in target/court/court.wav")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
        check(Path(tmp))
