"""Replay Echo Court and reopen a checkpoint across three host backends."""
import json
import random
import tempfile
from pathlib import Path

from differential import ROOT, build, observe

SOURCE = ROOT / "examples/echo-court.s"


def inputs():
    rng = random.Random(2026)
    return [rng.randrange(4) for _ in range(600)]


def simulate(keys, width=24, right=None):
    rival, returns, faults = 8, 0, 0
    x, y, dx, dy, paddle, hits, misses = 8, 0, 1, 1, 8, 0, 0
    for tick, key in enumerate(keys, 1):
        paddle = max(2, min(14, (paddle, paddle - 1, paddle + 1, 8)[key]))
        if right is not None:
            rival = max(2, min(14, (rival, rival - 1, rival + 1, 8)[right[tick - 1]]))
        x += dx
        y += dy
        event = "move"
        if y in (0, 16):
            dy *= -1
            event = "wall"
        if x == width:
            dx = -1
            event += " right"
            if right is not None:
                if abs(y - rival) <= 2:
                    returns += 1
                    event += " hit"
                else:
                    faults += 1
                    event += " miss"
        if x == 0:
            dx = 1
            if abs(y - paddle) <= 2:
                hits += 1
                event += " hit"
            else:
                misses += 1
                event += " miss"
        extra = "" if right is None else f" {rival} {returns} {faults}"
        yield f"{tick} {x} {y} {dx} {dy} {paddle} {hits} {misses}{extra} {event}"


def replay(command, keys, expected, *options, error=False):
    result = observe(command, [" ".join(map(str, keys)), *options])
    rows = result["stdout"].strip().splitlines()
    rows = [s.strip() for s in rows]
    if result["status"] != (2 if error else 0) or result["stderr"]:
        raise SystemExit(f"{command}: {result['status']} {result['stderr']} {rows[-2:]}")
    if rows != expected:
        for i, (actual, want) in enumerate(zip(rows, expected)):
            if actual != want:
                raise SystemExit(f"{command} row {i}: {actual!r} != {want!r}")
        raise SystemExit(f"{command} returned {len(rows)} rows, expected {len(expected)}")


def main():
    keys = inputs()
    rows = list(simulate(keys))
    if not all(any(event in row for row in rows) for event in ["wall right", " hit", " miss"]):
        raise SystemExit("Replay lost collision coverage")
    with tempfile.TemporaryDirectory(dir=ROOT / "target") as tmp:
        src = Path(tmp) / SOURCE.name
        src.write_bytes(SOURCE.read_bytes())
        commands = [build(name, src) for name in ("machine", "native", "rust", "page")]
        right = keys[::-1]
        paired = list(simulate(keys, 21, right))
        for cmd in commands:
            replay(cmd, keys, rows)
            replay(cmd, keys, list(simulate(keys, width=21)), "arcade")
            replay(cmd, keys, paired, "duo", " ".join(map(str, right)))
            replay(cmd, [1, 2], ["slot-error"], "duo", "1", error=True)
            edge = [1] * 20 + [2] * 20 + [3]
            replay(cmd, edge, list(simulate(edge)))
        for index, writer in enumerate(commands[:3]):
            path = Path(tmp) / f"slot-{index}.s3db"
            reader = commands[(index + 1) % 3]
            replay(writer, keys[:300], rows[:300], "save", path)
            original = path.read_bytes()
            pending = Path(str(path) + ".pending")
            pending.write_bytes(b"incomplete")
            replay(writer, keys[:1], rows[:1] + ["slot-error"], "save", path, error=True)
            if path.read_bytes() != original or pending.read_bytes() != b"incomplete":
                raise SystemExit("Blocked save changed a file")
            replay(reader, keys[300:], rows[300:], "load", path)
            pending.unlink()
            for invalid in ("[2]", "[1,0,null]", "[1,0,25,1,1,1,8,0,0]",
                            "[1,0,8.5,1,1,1,8,0,0]", "[1,0,0,1,-1,1,8,0,0]",
                            "[1,0,8,1,1,1,8,0,0,0]"):
                path.write_text("s3-snapshot-v1\n" + json.dumps({"court": invalid}) + "\n")
                replay(reader, keys[:1], ["slot-error"], "load", path, error=True)
            right_log = " ".join(map(str, right[:300]))
            replay(writer, keys[:300], paired[:300], "save", path, right_log)
            replay(reader, keys[300:], paired[300:], "load", path, " ".join(map(str, right[300:])))
            for invalid in ('["2",0,8,0,1,1,8,0,0,8,0,0]', '[2,0,8,0,1,1,8,0,0,15,0,0]',
                            '[2,0,8,0,1,1,8,0,0,8,0]', '[2,0,8,0,1,1,8,0,0,8,0,1]',
                            '[2,0,8,0,1,1,8,0,0,8,0,0,0]', '[1,0,8,0,1,1,8,0,0]'):
                path.write_text("s3-snapshot-v1\n" + json.dumps({"court": invalid}) + "\n")
                before = path.read_bytes()
                replay(reader, [0], ["slot-error"], "sync", path, "0", error=True)
                if path.read_bytes() != before:
                    raise SystemExit("Failed sync overwrote checkpoint")
        print("Echo Court passed solo, arcade and duo across four runtimes and six cross-backend restores")
        print("Last tick", rows[-1])


if __name__ == "__main__":
    main()
