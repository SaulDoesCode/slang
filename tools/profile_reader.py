"""Count reader work in a self-build, then time uninstrumented compilers on that source."""
import argparse
from pathlib import Path
from statistics import median
from subprocess import check_output
from tempfile import TemporaryDirectory
from time import perf_counter_ns


def count_work(compiler, source, directory):
    instrumented = compiler.with_suffix(".s").read_bytes()
    probes = {
        "interns": b"first~ colon~ eq localPrefix.",
        "validated": b"character~ tilde~ eq invalid.",
        "searches": b"hash. heads bucket~ chain [l]",
        "probes": b"codes probe~ candidate [l]",
        "compared": b"chars here~ a [l]",
        "compound": b"callInputs~ pos# callResult~ length# expandRange.",
        "copied": b"kinds lastRecord~ savedKind [l] arguments lastRecord~ savedValue [l]",
    }
    init, report = [], []
    for name, site in probes.items():
        counter = b"reader_" + name.encode()
        assert instrumented.count(site) == 1, site
        instrumented = instrumented.replace(site, counter + b"; " + site)
        init.append(b"0 " + counter + b"#")
        report.append(counter + b"~ >")
    entry = b"mapCommands. buildProgram. finishImage."
    assert instrumented.count(entry + b" image byte_stdout") == 1
    instrumented = instrumented.replace(entry + b" image byte_stdout", b" ".join(init + [entry] + report))
    probe = directory / "probe"
    probe.write_bytes(check_output([compiler], input=instrumented))
    probe.chmod(0o700)
    counts = check_output([probe], input=source).split()
    assert len(counts) == len(probes)
    print(dict(zip(probes, map(int, counts))))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("compiler", type=Path, nargs="+", help="the first compiler supplies slangc.s")
    parser.add_argument("--runs", type=int, default=20)
    args = parser.parse_args()
    source = args.compiler[0].with_suffix(".s").read_bytes()
    with TemporaryDirectory() as temp:
        for compiler in args.compiler:
            print(compiler)
            count_work(compiler.resolve(), source, Path(temp))
    samples = {path.resolve(): [] for path in args.compiler}
    expected = check_output([next(iter(samples))], input=source)
    for i in range(args.runs + 2):
        for compiler in (samples if i % 2 else reversed(samples)):
            start = perf_counter_ns()
            image = check_output([compiler], input=source)
            elapsed = perf_counter_ns() - start
            assert image == expected, compiler
            if i >= 2:
                samples[compiler].append(elapsed / 1e6)
    for compiler, times in samples.items():
        print(f"{compiler.parent.name} on {args.compiler[0].with_suffix('.s')}  {median(times):.3f} ms")


if __name__ == "__main__":
    main()
