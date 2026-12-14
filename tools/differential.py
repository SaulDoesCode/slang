"""Generate bounded Slang programs and compare five execution paths."""
import argparse
import json
import operator
from pathlib import Path
import random
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
S3 = ROOT / "target/release/s3"
OUT = ROOT / "target/differential"
BACKENDS = ("machine", "page", "native", "llvm", "rust")
SEEDS = (73, 1949, 65537)
MULTIWAY = (75, 88, 83)


def generate(seed):
    rng = random.Random(seed)

    def number():
        return rng.randint(2, 9)

    # Each block starts and ends with an empty line and owns its bindings.
    # Every generated lane step consumes one number and returns one number.
    steps = [f"{number()} ~op~ =~" for _ in range(rng.randint(2, 4))]
    for _ in range(rng.randrange(4)):
        steps.insert(rng.randrange(len(steps) + 1), f"{number()} {rng.choice('+-*')} =~")
    op, alt = rng.sample("+-*", 2)
    lane = """args 0 count [l]
{OP} op`
{{ALT} op`} scale$
argc~ 2 == scale.? //
{n~ xs l} fill$ count~ fill &&&
{{STEPS} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys result l/ {~result~} >
xs original l/ {~original~} >
""".replace("OP", op).replace("ALT", alt).replace("STEPS", " ".join(steps))
    control = """{raw| 2 * =~} {2 / =~ raw#} level proxy
argc~ 1 {LOW} 2 {HIGH} {0} match level.set..
level.get.. LIMIT {CMP} check saved#
argc~ 2 ==
saved~ {level.get..} {0} guard >
{true} >? //
{false} >! //
""".replace("LOW", str(number())).replace("HIGH", str(number())).replace(
        "LIMIT", str(number())).replace("CMP", rng.choice(["<<", ">>", "=", "!="]))
    blocks = [lane, control]
    for i in range(rng.randint(1, 4)):
        expr = " ".join(f"{number()} {rng.choice('+-*')} =~" for _ in range(number()))
        blocks.append(f"{{{{argc| {expr}}} ~}} calc{i}$ calc{i}.. >\n")
    rng.shuffle(blocks)
    # The selected parse error must leave preceding effects intact.
    blocks.append("""{x#} source` {{'bad} source`} bad$ argc~ 3 == bad.? //
{{~source~} ~} exec$ 4 exec.. {good} >
""")
    cases = [[str(n)] + extra for n in (0, 1, rng.choice([7, 15, 31, 65, 101]))
             for extra in ([], ["alt"])]
    return blocks, cases + [["3", "alt", "bad"]]


def multiway(seed):
    """Vary coefficients, operations, or both beyond the expansion budget."""
    rng = random.Random(seed)
    family = seed % 3
    count = rng.randint((3, 5, 7)[family], 8)
    depth = (2, 1, 3)[family]
    ops = rng.sample("+-*", 3)
    gains = [v * rng.choice((-1, 1)) for v in rng.sample(range(3, 19), count)]
    # Prediction orders spellings lexically. Alternate adjacent operators in
    # that order so the last two arms cannot share a coefficient by accident.
    gains.sort(key=lambda n: f"{n} ")
    arms = [[(gain, ops[(step + (i if family else 0)) % 3]) for step in range(depth)]
            for i, gain in enumerate(gains)]
    scripts = [" ".join(f"{n} {op} =~" for n, op in arm) for arm in arms]
    blocks = ["args 0 count [l]\n{" + scripts[0] + "} action`\n"]
    for i, script in enumerate(scripts[1:], 1):
        blocks.append("{{" + script + "} action`} " + f"opt{i}$ argc~ {i+1} == opt{i}.? //\n")
    blocks.append("""{n~ xs l} fill$ count~ fill &&&
{{~action~} ~} apply$
⟪xs…⟫ apply.. ⨝ ys into
ys result l/ {~result~} >
xs original l/ {~original~} >
""")
    width = rng.choice([7, 15, 31, 65, 101])
    cases = [[str(width)] + ["alt"] * i for i in range(count + 1)]
    cases += [["0"], ["1", "alt"]]
    return blocks, cases, arms, (1, count, 0)[family]


def verify_arithmetic(arms, args, result):
    arm = arms[(len(args) - 1) % len(arms)]
    values = list(range(int(args[0])))
    expected = values
    for n, op in arm:
        apply = {"+": operator.add, "-": operator.sub, "*": operator.mul}[op]
        expected = [apply(x, n) for x in expected]
    if result["stdout"].split() != list(map(str, expected + values)):
        raise SystemExit(f"Unexpected arithmetic for {args}, {arm}: {result}")


def build(name, source, kernels=None):
    if name == "machine":
        return [S3, "run", source]
    if name == "page":
        return ["node", "tools/differential.mjs", source]
    binary = source.parent / name
    flags = ["build", "--no-fold"] if name == "rust" else [name, "--strict", "--report"]
    proc = subprocess.run([S3, *flags, source, "-o", binary], cwd=ROOT,
                          capture_output=True, timeout=180)
    if proc.returncode:
        raise RuntimeError(f"{name} build failed: {proc.stdout!r} {proc.stderr!r}")
    if name != "rust":
        report = json.loads(proc.stdout)
        if not (report["accepted"] and report["strict"] and report["mode"] == name
                and (name != "llvm" or report["llvm_kernels"] > 0)):
            raise RuntimeError(f"Unexpected backend: {report}")
        if kernels is not None:
            key = "llvm_kernels" if name == "llvm" else "rust_kernels"
            if report[key] != kernels or report["rust_maps"] != int(kernels == 0):
                raise SystemExit(f"Expected {kernels} kernels for {source}: {report}")
    return [binary]


def observe(command, args):
    proc = subprocess.run([*command, *args], cwd=ROOT, input=b"", capture_output=True, timeout=10)
    return dict(status=proc.returncode, stdout=proc.stdout.decode(), stderr=proc.stderr.decode())


def difference(left, right):
    for key in ("status", "stderr", "stdout"):
        if left[key] != right[key]:
            a, b = str(left[key]).splitlines(True), str(right[key]).splitlines(True)
            for i in range(max(len(a), len(b))):
                if a[i:i+1] != b[i:i+1]:
                    return key, a[i:i+1], b[i:i+1]


def signature(left, right):
    # Printing starts each new row with a newline. Removing a later print
    # can turn the mismatching row into the final, unterminated row.
    diff = difference(left, right)
    if diff and diff[0] == "stdout":
        _, a, b = diff
        if [x.rstrip("\n") for x in a] != [x.rstrip("\n") for x in b]:
            diff = ("stdout", [x.rstrip("\n") for x in a], [x.rstrip("\n") for x in b])
    return left["status"], right["status"], diff


def shrink(blocks, args, reproduces, *, many=False):
    # Delete independent units, then try smaller lists with the same selector.
    # Multiway cases need their list input, default binding and output map.
    candidates = blocks[1:-1] if many else blocks.copy()
    for block in candidates:
        trial = blocks.copy()
        trial.remove(block)
        if trial and reproduces(trial, args):
            blocks = trial
    for n in range(min(int(args[0]), 8)):
        trial = [str(n), *args[1:]]
        if reproduces(blocks, trial):
            args = trial
            break
    return blocks, args


def reduce_failure(source, name, blocks, args, expected, actual, *, many=False):
    wanted = signature(expected, actual)

    compiled = None
    command = None
    pair = None

    def reproduces(trial, inputs):
        nonlocal compiled, command, pair
        if name == "llvm" and not any("⨝" in block for block in trial):
            return False
        if compiled != trial:
            compiled = None
            source.write_text("".join(trial), encoding="utf8")
            try:
                command = build(name, source)
            except RuntimeError:
                return False
            compiled = trial
        pair = observe(build("machine", source), inputs), observe(command, inputs)
        return signature(*pair) == wanted

    small, inputs = shrink(blocks, args, reproduces, many=many)
    if not reproduces(small, inputs):
        raise SystemExit("Mismatch did not repeat. Original program retained.")
    return small, inputs, pair


def save(folder, blocks, args, name, expected, actual):
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "case.s").write_text("".join(blocks), encoding="utf8")
    data = dict(args=args, backend=name, machine=expected, observed=actual)
    (folder / "case.json").write_text(json.dumps(data, indent=2) + "\n", encoding="utf8")


def check(seed, replay, *, many=False):
    arms = kernels = None
    if many:
        blocks, cases, arms, kernels = multiway(seed)
    else:
        blocks, cases = generate(seed)
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        source = Path(tmp) / "test.s"
        source.write_text("".join(blocks), encoding="utf8")
        if replay:
            print(source.read_text(encoding="utf8"), flush=True)
        flag = "--multiway" if many else "--replay"
        print(f"seed {seed} — python3 tools/differential.py {flag} {seed}", flush=True)
        reference = [observe(build("machine", source), args) for args in cases]
        for args, result in zip(cases, reference):
            bad = not many and len(args) == 3
            if result["status"] != int(bad) or (bad and "parse: unclosed '" not in result["stderr"]):
                raise SystemExit(f"Invalid generated case {args}: {result}")
            if many:
                verify_arithmetic(arms, args, result)
        for name in BACKENDS[1:]:
            if name == "llvm" and kernels == 0:
                proc = subprocess.run([S3, "llvm", "--strict", "--report", source,
                                       "-o", source.with_suffix(".ll")],
                                      cwd=ROOT, capture_output=True, timeout=180)
                report = json.loads(proc.stdout)
                if not (proc.returncode == 2 and not report["accepted"] and report["strict"]
                        and report["mode"] == "native" and report["llvm_kernels"] == 0
                        and report["rust_maps"] == 1):
                    raise SystemExit(f"Expected strict LLVM rejection: {report}")
                print("Strict LLVM rejected the generic Rust map as expected")
                continue
            command = build(name, source, kernels)
            for args, expected in zip(cases, reference):
                actual = observe(command, args)
                if expected != actual:
                    folder = OUT / (f"multiway-{seed}" if many else str(seed))
                    save(folder / "original", blocks, args, name, expected, actual)
                    print(f"{name} {args} first difference: {difference(expected, actual)}", flush=True)
                    small, inputs, pair = reduce_failure(
                        source, name, blocks, args, expected, actual, many=many)
                    save(folder / "reduced", small, inputs, name, *pair)
                    raise SystemExit(f"Mismatch saved in {folder}")
            print(f"{name}: {len(cases)} inputs matched", flush=True)


def fixture(folder):
    """Check a saved failure without depending on the generator version."""
    case = json.loads((folder / "case.json").read_text(encoding="utf8"))
    with tempfile.TemporaryDirectory(dir=OUT) as tmp:
        source = Path(tmp) / "test.s"
        source.write_bytes((folder / "case.s").read_bytes())
        for name in ("machine", case["backend"]):
            actual = observe(build(name, source), case["args"])
            diff = difference(case["machine"], actual)
            if diff:
                raise SystemExit(f"{folder} {name} first difference: {diff}")
        print(f"{folder} regression passed")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--seed", type=int, action="append", help="repeat for a custom suite")
    group.add_argument("--replay", type=int, help="show and rerun one generated program")
    group.add_argument("--multiway", type=int, help="show and run a generated selector chain")
    group.add_argument("--fixture", type=Path, help="check a trusted saved case directory")
    options = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if options.fixture:
        return fixture(options.fixture)
    if options.multiway is not None:
        return check(options.multiway, True, many=True)
    if options.seed is None and options.replay is None:
        for seed in MULTIWAY:
            check(seed, False, many=True)
        for path in sorted((ROOT / "tools/regressions").glob("*/case.json")):
            fixture(path.parent)
    for seed in ([options.replay] if options.replay is not None else options.seed or SEEDS):
        check(seed, options.replay is not None)


if __name__ == "__main__":
    main()
