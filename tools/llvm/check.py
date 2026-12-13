"""Compile a lane body in s and verify the emitted LLVM against s and Rust."""
import ctypes as ct
import os
from pathlib import Path
import struct
import subprocess

from llvmlite import binding as llvm

ROOT = Path(__file__).resolve().parents[2]
EXT = ".exe" if os.name == "nt" else ""
S3 = ROOT / "target/release" / ("s3" + EXT)
OUT = ROOT / "target/llvm"
EMIT = ROOT / "tools/llvm/kernel.s"
LOOP = ROOT / "tools/parity/lanes.s"
BODY = "2 * =~ 1 + =~ 3 / =~"
MAP = ct.CFUNCTYPE(None, ct.POINTER(ct.c_double), ct.c_uint64)


def run(*cmd, stdin=""):
    result = subprocess.run(cmd, cwd=ROOT, input=stdin.encode(), capture_output=True, timeout=180)
    if result.returncode or b"built with the machine" in result.stderr:
        raise SystemExit(f"{cmd} failed or fell back\n{result.stderr.decode()}\n{result.stdout[:256]!r}")
    return result.stdout


def compile_map(emitter, body, name):
    text = run(S3, "run", EMIT, stdin=body + "\n")
    if text != run(emitter, stdin=body + "\n"):
        raise SystemExit("Compiled emitter disagrees with the machine")
    (OUT / (name + ".ll")).write_bytes(text)
    module = llvm.parse_assembly(text.decode())
    module.verify()
    target = llvm.Target.from_default_triple().create_target_machine(cpu=llvm.get_host_cpu_name(), opt=3)
    module.triple = llvm.get_default_triple()
    module.data_layout = str(target.target_data)
    passes = llvm.create_pass_builder(target, llvm.create_pipeline_tuning_options(speed_level=3))
    passes.getModulePassManager().run(module, passes)
    module.verify()
    (OUT / (name + ".opt.ll")).write_text(str(module), encoding="utf8")
    (OUT / (name + ".asm")).write_text(target.emit_assembly(module), encoding="utf8")
    engine = llvm.create_mcjit_compiler(module, target)
    engine.finalize_object()
    address = engine.get_function_address("s_map")
    if not address:
        raise SystemExit("Missing s_map symbol")
    return engine, MAP(address)


def check():
    llvm.initialize_native_target()
    llvm.initialize_native_asmprinter()
    OUT.mkdir(parents=True, exist_ok=True)
    emitter, native, hand = (OUT / (stem + EXT) for stem in ("emit", "native", "hand"))
    run(S3, "native", EMIT, "-o", emitter)
    run(S3, "native", LOOP, "-o", native)
    run("rustc", "--edition=2021", "-O", "-Ctarget-cpu=native", ROOT / "tools/parity/hand.rs", "-o", hand)
    for body in ("2 ^ =~", "2 *", "bad * =~", "1.5 + =~", "2 + nope"):
        for cmd in ([S3, "run", EMIT], [emitter]):
            result = subprocess.run(cmd, input=(body + "\n").encode(), capture_output=True, cwd=ROOT)
            if result.returncode != 2 or b"define void" in result.stdout:
                raise SystemExit(f"Invalid lane accepted or wrong diagnostic for {body}")
    engine, kernel = compile_map(emitter, BODY, "map")
    kernel(None, 0)
    count = 0
    for n, rounds in ((6, 1), (17, 3), (2047, 2), (2048, 2), (2049, 5), (65537, 2)):
        args = [str(n), str(rounds), "dump"]
        expected = run(S3, "run", LOOP, *args)
        if run(native, *args) != expected or run(hand, *args) != expected:
            raise SystemExit(f"Reference outputs differ at {n} lanes")
        xs = (ct.c_double * n)(*range(n))
        for _ in range(rounds):
            kernel(xs, n)
        values = list(map(float, expected.splitlines()[1].split()))
        if len(values) != n or bytes(xs) != struct.pack(f"={n}d", *values):
            raise SystemExit(f"LLVM result differs at {n} lanes, {rounds} rounds")
        count += n
    other_engine, other = compile_map(emitter, "5 - =~ -2 * =~", "subtract")
    v = (ct.c_double * 3)(1, 5, 9)
    other(v, 3)
    if list(v) != [8, 0, -8]:
        raise SystemExit("Subtraction or signed literal failed")
    print(f"{count} lane results matched. Empty input and a second kernel passed. IR and assembly in {OUT}")


if __name__ == "__main__":
    check()
