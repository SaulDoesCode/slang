# Echo Court

[Echo Court](examples/echo-court.s) is a headless paddle game written in s. Each input advances one simulation tick at 60 Hz. Paste a space-separated log as one argument. Use 0 to hold, 1 to move up, 2 to move down and 3 to center the paddle.

```sh
cargo build --release --locked
target/release/s3 run examples/echo-court.s "1 2 0 3"
target/release/s3 run examples/echo-court.s "1 2 0 3" save court.s3db
target/release/s3 run examples/echo-court.s "0 1" load court.s3db
python3 -B tools/check_echo.py
```

Use a disposable file for the example. Saving publishes the `court` key and replaces its previous value. Loading starts with the next tick. Supply only the unplayed suffix of the input log. The page machine runs the simulation without file access.

Each output row contains tick, x, y, horizontal and vertical velocity, paddle center, hits, misses and ordered events. The ball starts at (8, 0) with velocity (1, 1). The paddle covers five rows. A miss counts separately and returns the ball to play. At tick 16 the ball reaches the corner. The vertical event precedes the horizontal event.

```text
16 24 16 -1 -1 8 0 0 wall right
```

The [replay check](tools/check_echo.py) uses 600 inputs from Python's random generator seeded with 2026. An independent integer simulation checks every row from the machine, unfolded Rust build, strict native and JavaScript page machine under Node. It also drives the paddle to both limits. The main log ends on tick 600 with 10 hits and 2 misses.

The version 1 JSON array holds the version followed by the eight numeric fields in output order. Events have already been consumed at the save boundary. The simulation has no internal random draws or pending audio. Loading checks the version, numeric fields, court bounds, directions and counters. These checks assume trusted local saves. They do not prove a state was reachable.

Three writer and reader combinations exchange the tick 300 save in separate processes. Before each restore the test places a partial pending file beside the store, attempts a conflicting save and checks that both files survive byte for byte. It also rejects malformed and future slots. This exercises [snapshot publication](DATA.md) with a preexisting sidecar. Actual process termination during a write and power loss remain untested.

## Changing script choices

The [selector experiment](tools/parity/selector_trace.py) reuses the game's input keys as arithmetic selectors. It measures a synthetic map workload. It does not time the simulation. Each key adds 3, 5, 7 or 11 to every element.

- [Shared](tools/parity/trace.s) interpolates a coefficient and emits one loop.
- [Split](tools/parity/trace-split.s) selects whole scripts including subtraction of negative numbers and emits three loops.
- [Generic](tools/parity/trace-generic.s) adds unused alternatives to exceed the expansion budget. Its dispatch chain differs from the other programs, so the comparison includes more than loop specialization.
- [Rust](tools/parity/trace.rs) applies a direct numeric loop.

```sh
python3 -B tools/parity/selector_trace.py
python3 -Bu tools/parity/selector_trace.py --repeats 20
```

The default check compares every intermediate list on a short sequence at widths 0, 1, 7, 8, 31, 64, 1,024 and 4,096. It checks all nine full traces at width 7. Instrumented runs at width 31 confirm one dispatch per tick on the four specialized builds. Timing runs separately, rotating process order and verifying each final list. The report includes build time, binary size, arm counts, raw milliseconds, medians and nearest-rank p95. Use enough samples for tail estimates.

### First local sample

Whole-process medians in milliseconds on one Linux x86-64 host, width 4,096, five runs per cell. The first four rows run 200 maps. The game input runs 600. Each of the four choices also took a turn receiving 95% of the inputs. See the script to regenerate the full matrix.

| Input | Shared native | Shared LLVM | Split native | Split LLVM | Generic native | Rust |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Fixed | 3.15 | 4.63 | 3.74 | 5.14 | 441.67 | 3.18 |
| Alternating | 3.62 | 3.34 | 2.81 | 2.54 | 385.56 | 4.52 |
| Shuffled equal counts | 5.88 | 3.62 | 3.73 | 3.57 | 454.21 | 5.97 |
| Bursts | 3.83 | 4.12 | 2.64 | 3.94 | 459.45 | 3.71 |
| Court | 4.29 | 5.94 | 4.21 | 4.12 | 1,881.13 | 5.87 |

The 72 workload combinations across six builds produced 2,160 timed samples. Startup, log parsing, initialization, output formatting and concurrent builds can affect the results. No consistent winner emerged between shared and split code. Keep the existing size budget until warm in-process measurements on a second CPU support a change.
