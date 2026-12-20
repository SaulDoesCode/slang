"""Check the data words across the machine and both Rust build paths."""
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
EXT = ".exe" if os.name == "nt" else ""
S3 = ROOT / "target" / "release" / ("s3" + EXT)
JSON = ROOT / "core" / "tests" / "cases" / "json.s"


def invoke(folder, *cmd, stdin=b""):
    child = subprocess.run(cmd, cwd=folder, input=stdin, capture_output=True, timeout=180)
    if child.returncode:
        raise SystemExit(f"{cmd} failed\n{child.stderr.decode()}")
    return child.stdout


def check(src, expected, stdin=b""):
    for mode in ("run", "native", "build"):
        with TemporaryDirectory() as d:
            folder = Path(d)
            program = folder / src.name
            program.write_bytes(src.read_bytes())
            if mode == "run":
                command = [S3, mode, program]
            else:
                binary = folder / ("demo" + EXT)
                if mode == "native":
                    report = json.loads(invoke(folder, S3, mode, "--strict", "--report", program, "-o", binary))
                    if (report["schema"] != "s3.backend.v1" or report["mode"] != "native"
                            or not report["accepted"] or "embedded_data" not in report["dependencies"]):
                        raise SystemExit(f"Expected native data operations: {report}")
                else:
                    invoke(folder, S3, mode, program, "-o", binary)
                if list(folder.glob("*.s3db*")):
                    raise SystemExit("Compilation touched a store")
                command = [binary]
            output = invoke(folder, *command, stdin=stdin)
            if output != expected:
                raise SystemExit(f"{src.name} {mode}: expected {expected!r}, got {output!r}")
            print(src.name, mode, "ok", flush=True)


if __name__ == "__main__":
    with TemporaryDirectory() as d:
        append = Path(d) / "append.s"
        append.write_text("""events.s3db {-} cafe status byte_publish
events.s3db cafe abcdef size byte_append size~ >
events.s3db cafe 11 problem byte_append problem~ >
events.s3db 0 0 loaded byte_read loaded~ >""", encoding="ascii")
        check(append, b"\n 5\n file changed\n cafeabcdef")
    check(JSON, JSON.with_suffix(".out").read_bytes())
    check(ROOT / "examples/framed.s", "\n timeout\n 5 hi λ\n empty frame\n frame too large\n unknown endpoint".encode())
    check(ROOT / "examples/datagram.s", b"\n same peer\n 4 4 00ff0041\n empty packet 0\n timeout")
    check(ROOT / "examples/save.s", '\n Ada "λ"\n orb\n ["current","slot1"]'.encode(), 'Ada "λ"\n'.encode())
