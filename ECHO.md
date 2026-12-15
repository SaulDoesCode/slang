# Echo Court

[Echo Court](examples/echo-court.s) is a paddle game written in s with a [playable browser version](#play-offline) and a headless replay. Each input advances one simulation tick at 60 Hz. Paste a space-separated log as one argument. Use 0 to hold, 1 to move up, 2 to move down and 3 to center the paddle.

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

## Two players and loopback replay

Use equal-length left and right logs. The right paddle occupies column 21. Each player scores one point per successful return. Duo appends the right paddle center, returns and faults before the events. A right contact emits `right hit` or `right miss`.

```sh
target/release/s3 run examples/echo-court.s "1 1 0" duo "2 2 0"
target/release/s3 run examples/echo-court.s "1 1 0" save pair.s3db "2 2 0"
target/release/s3 run examples/echo-court.s "2 0" sync pair.s3db "1 0"
python3 -B tools/check_peers.py
```

A right log selects version 2 for save, load and sync. The array contains `[2,tick,x,y,dx,dy,paddle,hits,misses,rival,returns,faults]`. A slot must match the selected mode. Use `load` for read-only replay or `sync` to load and commit the next batch. Check the exit status before treating printed rows as committed.

The first [loopback check](tools/check_peers.py) uses a Python driver for transport and two Slang backends for simulation. Strict native sends the tick 300 snapshot to the interpreter. Each side has its own store. The driver opens fresh sockets and transfers the latest checkpoint again at tick 450.

TCP frames start with a big-endian 32-bit byte count capped at 4,096 bytes. The driver rejects truncated and oversized frames. Each UDP packet contains a big-endian 32-bit tick and a one-byte key. The driver sends 30 ticks in reverse order, omits multiples of seven, repeats delivered multiples of five and inserts a stale packet. Each receiver reads up to 64 packets for up to 40 ms, ignores invalid or stale packets, accepts identical repeats and rejects conflicting keys. It requests missing zero-based offsets over TCP and receives keys in request order.

Both sides wait for repairs before advancing. The test compares every tick against an independent simulation, compares the stores byte for byte after each batch, then replays the recovered logs offline from tick 300. This is a local batch test. Live play across machines still needs persistent peers, latency handling and independent clocks.

## Persistent Slang peers

Run two processes from the same directory. Use fresh disposable paths for the two saves and the port file. The host publishes a full loopback address and waits up to 15 seconds. Start the second command during that interval. The joining process takes its initial state from the host and replaces its own slot on success.

```sh
# Terminal 1
target/release/s3 run examples/echo-court.s "0" save host.s3db "0"
target/release/s3 run examples/echo-court.s "1 1 0 2 2 0" host host.s3db court.port clean
```

```sh
# Terminal 2, once court.port contains the new address
target/release/s3 run examples/echo-court.s "2 0 2 0 1 1" join guest.s3db "$(cat court.port)" clean
```

The host controls the left paddle. Each process receives only its own recorded keys. Slang keeps a TCP connection and a UDP socket open throughout the simulation. [Framed TCP messages](DATA.md#framed-tcp) carry the version 2 state, UDP endpoints and a handshake that checks log length and tick. Each peer sends a UDP packet containing the decimal tick and key separated by a colon. A receiver checks the sender, tick and key, trying up to four packets with a 4 ms receive timeout. Both peers send `ok` or `retry` over TCP. A retry requests that tick's packet over TCP before either side can use the missing input.

Replace `clean` with `test` on either side to skip every seventh tick's packet and duplicate every fifth transmitted tick by tick number. Both peers compare the final state before committing separately. Check both exit codes. The two saves do not form one atomic transaction.

The [test driver](tools/check_peers.py) launches a strict native process and an interpreter, swaps their roles, checks every output row and compares the resulting files. It also checks mismatched input counts and a peer exiting after two ticks. Only use trusted local peers. Each connect, send and receive has a two-second deadline. Frames are limited to 4,096 bytes. The test sends an oversized header and a stalled checkpoint to both backends and checks that the previous slot survives. This mode runs recorded input as fast as the peers agree. Interactive keyboard play remains local to the browser.

### Small TCP writes

With the earlier line protocol at revision `38989da` on one Linux loopback host, the median time for ticks 301–600 with an interpreted host in `clean` mode and a native guest in `test` mode was 0.364 s with [TCP_NODELAY](DATA.md#tcp-for-small-messages) and 4.704 s with system defaults. Each configuration ran three times with the same compiler and inputs. Timing includes process startup and saving, excluding compilation. The fast runs repaired 43 inputs. Default runs repaired 141, including additional timeouts. To repeat the comparison at that revision, change only the example's `cn` and `an` modes to `c` and `a` in a second copy and compare the asymmetric session lines from the driver. These numbers measure the whole local protocol, including its timeout behavior.

## Play offline

With the web dependencies installed, build the standalone game from the repository root.

```sh
cargo build --release --locked -p s3-cli
npm ci --prefix studio/web
node studio/web/court/build.mjs
```

Open `target/court/echo-court.html` in a browser. Press Start or touch the court. Use ↑ and ↓ or drag toward a target row. Click 1P to switch to two players and reset the court. W and S move left, arrow keys move right. Space pauses and resumes. Reset starts a new game. The bundle embeds the Slang programs and page machine and needs no server. Hosted builds are paused. Copy the generated HTML directly to another device.

**Flow** toggles a moving field that bends around the ball and pulses at each collision. It starts off when the browser requests reduced motion. The footer shows the rendering backend. Append `#cpu` to force the lower-resolution CPU path. Edit [the Slang shader](examples/echo-current.s) and rebuild to change both renderers. See [pixel shaders](WGSL.md#pixel-shaders) for the coordinate and color conventions.

The game caches the glow around each paddle and the ball as sprites. An eight-tick history draws the ball trail even when several simulation ticks occur between display frames.

The interactive game uses the same Slang step as the replay. The original court returns to row 8 every 48 ticks, so the arcade variant moves the right wall from column 24 to 21. This changes the return interval to 42 ticks and varies the contact row. Try `target/release/s3 run examples/echo-court.s "1 2 0 3" arcade`. Version 1 saves retain the original court dimensions. Arcade mode has no persistent saves.

The [frame clock](studio/web/court/runtime.js) derives the number of due ticks from elapsed microseconds. Each display frame runs up to eight ticks and carries any debt forward. Rendering interpolates the two latest positions one tick behind the simulation. The replay checks run at 30, 60 and 144 Hz, both uninterrupted and with a half-second gap. Live play pauses on focus loss. During a stall, live catch-up ticks use the currently held input. The replay instead supplies a separate recorded key for every tick.

## Sprite batches and impacts

A return throws mint sparks into the court. A miss produces a shorter red spray that falls faster. Wall and solo right-edge impacts use lavender and orange sparks. A successful return also compresses the ball and pushes the paddle back for six ticks. These are visual effects. The simulation still uses integer contact positions. Turn **Flow** off to suppress the field, sparks and recoil.

Edit [echo-sparks.s](examples/echo-sparks.s) and rebuild the offline game to change the fan. Each of the 24 rows contains speed away from the surface, sideways speed, lifetime in ticks and streak length in foreground pixels. The build runs the Slang source once. The [emitter](studio/web/court/effects.js) rotates through six burst slots and evaluates position at the interpolated presentation tick. It rotates the fan according to contact side and uses the tick to vary the ordering. Each burst expires after at most 24 ticks. Newer bursts replace the oldest if all slots are occupied.

The [sprite batch](studio/web/court/sprites.js) takes atlas rectangles, destination centers, dimensions, opacity and rotation. The game creates one sheet of glowing sprites and reserves 155 instances for six full fans, eight trail dots, both paddles and one ball. Each instance occupies 44 bytes. The reused CPU array and GPU buffer each hold 6,820 bytes. Only the active prefix is uploaded. One instanced triangle-strip draw renders the sprite layer in order. The field and ripple layers draw separately. Canvas 2D reads the same instance records when WebGPU is unavailable or lost. Only the previous ripple rectangle needs restoring on the court markings layer between resets.

Run `node tools/check_sprites.mjs` after building the release CLI. The 600-tick two-player replay with stationary paddles peaked at 36 sparks. The check also saturates the ring, verifies expiration and repeats samples at identical times. After building the page, run `python3 -B studio/web/test/gpu.py` for the [browser replay](studio/web/test/sprites.mjs). Two local Chromium SwiftShader runs averaged 7.74 and 5.40 ms per frame across 120 measured ticks each after eight warmup ticks. Each used one sprite draw per frame, peaking at 47 instances and 2,068 uploaded sprite bytes. This measures game logic and rendering through WebGPU queue completion every eight frames, excluding browser presentation. Physical GPU timing remains open.

## Sound and offline rendering

Open `target/court/sound.html` after the [offline build](#play-offline). Select a patch, edit its parameters and press **Play voice**. The upper trace shows the full 128 ms clip. The lower trace shows the first 8 ms. An edited voice renders in a worker running the Slang page machine. Save a mono WAV or copy the patch line into [echo-voices.s](examples/echo-voices.s) and rebuild the game. Edits last until you switch patches or close the page.

### Programming a voice

[voice.s](examples/voice.s) takes nine integers and prints 6,144 signed samples at 48 kHz. This example plays the curved center-hit waveform at 600 Hz.

```sh
target/release/s3 run examples/voice.s 3 80 124 64 1024 44 4928 0 1
```

| Argument | Meaning |
| --- | --- |
| Wave | 0 triangle, 1 rising saw, 2 square, 3 curved triangle |
| Period | 2–48,000 samples per cycle. Frequency is 48,000 divided by period |
| Peak | Attack target, 0–255 |
| Attack | Samples from zero to peak |
| Decay | Samples from peak to sustain |
| Sustain | Held level, 0 through peak |
| Release | Samples from sustain to silence |
| Filter | 0 dry, 1 smooth, 2 bright |
| Tap spacing | 1 through half the period, rounded down |

The editor and build check ranges. Supply valid arguments when running the script directly. Attack, decay and release each require at least one interval and together take at most 6,143. The remaining intervals hold sustain. The gain and output sample round down. The oscillator quantizes each cycle to 256 phase positions. The curved shape bends each triangular half-cycle into a parabola.

Filtering precedes the envelope. Smooth averages the center sample twice and each neighbor once, dividing by four. Bright subtracts that smooth signal from the center. The taps wrap through the periodic oscillator. Spacing above one gives a comb response. Every lane can reconstruct its neighbors independently without carrying state across blocks.

### Contact routing

The [Slang patch list](examples/echo-voices.s) also produces 17 rows of zero-based patch indices. Each row has four columns in wall, right rail, hit and miss order. Wall and rail read the ball's vertical coordinate. Paddle contacts read absolute distance from the active paddle center. Edge hits sound brighter than center hits. Near misses sound higher than wide misses. In two-player games the right paddle emits its own hit or miss and suppresses the rail sound.

The build renders eight clips once. The game decodes 98,304 bytes of PCM into reusable Web Audio buffers when sound starts. Each collision selects a buffer and schedules it on the tick clock. Playback rebases after stalls. Device latency and resampling depend on hardware and browser. [echo-tone.s](examples/echo-tone.s) remains the simple triangle example used by Gloam.

```sh
cargo build --locked --release
python3 -B tools/check_court.py
target/release/s3 wav target/court/court.score -o my-replay.wav
```

The check writes a ten-second single-player arcade replay to `target/court/court.wav` and a reusable text score beside it. The [native mixer](cli/src/wav.rs) accepts a UTF-8 score containing the following records, one per line.

```text
length 48000
clip tap 0 12000 6000 0 -6000 -12000 0
at 0 tap
at 24000 tap
```

Use one length in samples, unique clip names with signed 16-bit decimal samples, and nondecreasing zero-based start positions. Define the length and referenced clips before events. Simultaneous events mix in a wide accumulator. The writer clamps once per output sample and cuts off tails at the declared length. It refuses to overwrite an existing file. The score stays in memory and the WAV streams in 512-frame blocks. A failed output write can leave an incomplete file.

The replay assigns tick 1 to sample 0, then advances by 800 samples per tick. [Tests](tools/check_court.py) compare all clip samples with an integer reference across interpreted s, strict native, linked LLVM and the page machine. They verify both players’ contact routing and check the entire mixed track against the Slang collision log. Run `python3 studio/web/test/sound.py` with Playwright and Chromium to compare an edited WAV download with CLI samples. Mixer unit tests vary block size from one frame to 4,096. The offline file is the exact reference for timing.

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
