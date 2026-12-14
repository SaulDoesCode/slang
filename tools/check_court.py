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


def check(folder):
    keys = inputs()
    rows = list(simulate(keys))
    payload = json.dumps(dict(keys=keys, rows=rows, paired=list(simulate(keys, 21, keys[::-1])))).encode()
    page = run("node", "studio/web/test/court.mjs", stdin=payload)
    browser = {line.split()[0]: list(map(int, line.split()[1:])) for line in page.splitlines()}
    source = folder / "echo-tone.s"
    source.write_bytes((ROOT / "examples/echo-tone.s").read_bytes())
    builds = [build(name, source) for name in ("machine", "native", "llvm")]
    clips = {}
    for name, period in PERIODS.items():
        reference = [(abs(4 * (i % period) - 2 * period) - period)
                     * min(i, (3071 - i) // 32) for i in range(3072)]
        if browser[name] != reference:
            raise SystemExit(f"Wrong page clip: {name}")
        for command in builds:
            actual = list(map(int, run(*command, str(period)).split()))
            if actual != reference:
                raise SystemExit(f"Wrong samples: {command} {name}")
        clips[name] = actual

    duration = 800 * len(rows)
    score = [f"length {duration}"]
    for name, clip in clips.items():
        score.append(f"clip {name} " + " ".join(map(str, clip)))
    mix = [0] * duration
    replay = run(S3, "run", SOURCE, " ".join(map(str, keys)))
    if [line.strip() for line in replay.strip().splitlines()] != rows:
        raise SystemExit("Unexpected Slang replay")
    for row in replay.strip().splitlines():
        fields = row.split()
        start = (int(fields[0]) - 1) * 800
        for event in fields[8:]:
            if event == "move":
                continue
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
    print("Six frame schedules matched. Four clips matched in four runtimes.")
    print(f"Verified {duration} mixed frames in target/court/court.wav")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
        check(Path(tmp))
