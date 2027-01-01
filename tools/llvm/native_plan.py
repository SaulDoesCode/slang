"""Compare complete sparse planner responses, including class and queue order."""
import os
from pathlib import Path
from random import Random
from statistics import median
from subprocess import check_output, run
from time import perf_counter

from native_unit import EMPTY, OUT, S3, WALK, compare_staged


def line(values):
    return " ".join(map(str, values)) + "\n"


def graph(labels, parents, stops, rows):
    return (line(int(i in labels) for i in range(256)) + line(parents) +
            line(stops) + "".join(line([len(row) // 2, *row]) for row in rows)).encode()


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    run([S3, "stages", "--plan", "-o", OUT], check=True, env=EMPTY)
    stage = OUT / "walk-plan"
    stages = [stage]
    if rebuilt := os.getenv("SLANG_PLAN"):
        stages.append(Path(rebuilt).resolve())
    rng = Random(718)
    cases = 0

    def compare(data):
        nonlocal cases
        expected = check_output([S3, "run", WALK], input=data)
        for tool in stages:
            actual = check_output([tool], input=data, env=EMPTY)
            assert actual == expected, (tool, cases, len(data), len(actual), len(expected))
        cases += 1

    # Permute state IDs so parents can occur after children. Include both
    # ways to obtain width 256, with and without an absent-byte column.
    for used in range(257):
        labels = rng.sample(range(256), used)
        order = [0] + rng.sample(range(1, 8), 7)
        parents = [0] * 8
        for i in range(1, 8):
            parents[order[i]] = rng.choice(order[:i])
        rows = [[] for _ in parents]
        for label in labels:
            rng.choice(rows).extend((label, rng.randrange(8)))
        if labels:
            rows[0].extend((labels[0], 0, labels[0], 7))
        compare(graph(set(labels), parents, [rng.randrange(2) for _ in parents], rows))

    # A full row at each state forces multiple input refills.
    dense = graph(set(range(256)), [0] * 12, [0, 1] * 6,
                  [[v for i in range(256) for v in (i, (i+j) % 12)] for j in range(12)])
    compare(dense)
    # Maximum states and cells, a chain ending in state 32767, and a
    # first edge targeting root. Independently verify every output cell.
    n = 32768
    rows = [[0, 0, 0, 1, 14, n-1]] + [[]] * (n-1)
    data = graph(set(range(15)), [0, *range(n-1)], [0]*(n-1)+[1], rows)
    expected = ("".join(f"\n {x}" for x in [*range(1, 16), *([0]*241), 16, *range(n)]) +
                ("\n" + " 0000"*15 + " ffff")*n).encode()
    for tool in stages:
        assert check_output([tool], input=data, env=EMPTY) == expected, tool
    print(f"{len(stages)} planners, {cases} complete walk.s comparisons each, "
          f"{n*16} maximum-layout cells checked")
    directory = os.getenv("WALK_STAGES")
    commands = [[S3, "run", WALK]]
    if directory and (Path(directory) / "walk").is_file():
        commands.append([Path(directory).resolve() / "walk"])
    commands.extend([tool] for tool in stages)
    reference = check_output([stage], input=dense)
    elapsed = {cmd[-1]: [] for cmd in commands}
    for i in range(10):
        for cmd in commands[i % len(commands):] + commands[:i % len(commands)]:
            start = perf_counter()
            output = check_output(cmd, input=dense, env=EMPTY)
            duration = perf_counter() - start
            assert output == reference
            if i:
                elapsed[cmd[-1]].append(duration * 1000)
    for name, timings in elapsed.items():
        print(f"{name} 12 x 256 dense median including process and pipes: "
              f"{median(timings):.3f} ms")
    if directory:
        for tool in stages:
            compare_staged(tool, directory, "byte-walk", b"\n 3 3\n 5 3")


if __name__ == "__main__":
    main()
