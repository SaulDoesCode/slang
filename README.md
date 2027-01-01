# s³ 0.3

s is a right-aligned postfix language. Its one idea is the lane: a line of s splits into lanes, each lane runs the same words on its own line and its own copy of the names, and the lanes come back together at a join, filed by index. This repository is the s machine (Rust, and JavaScript for the page), its compiler to Rust, the freestanding Slang compiler for Linux x86-64, its standard library, the editors that draw lanes, and the places lanes are used.

[Feature and optimization roadmap](ROADMAP.md) · [Recovery status, Rust parity measurements and self-hosting plan](RECOVERY.md) · [Production roadmap and release checks](PRODUCTION.md) · [Backend reports and strict builds](BACKENDS.md)

[Write Slang pixel shaders](WGSL.md#pixel-shaders) · [Compile compute lanes to WGSL](WGSL.md) · [Play Gloam](GLOAM.md) · [Play Echo Court](ECHO.md#play-offline) · [Sound bench and native WAV](ECHO.md#sound-and-offline-rendering) · [Selector benchmarks](ECHO.md#changing-script-choices) · [HTTP apps in Slang](HTTP.md) · [JSON, framed TCP, UDP and transactional saves](DATA.md) · [Compile numeric forks with s3 llvm](tools/llvm/README.md)

[Check finite laws](BEND.md#finite-laws) · [Build a freestanding Linux executable](BACKENDS.md#standalone-linux-x86-64) · [Compile a list pipeline into one loop](BACKENDS.md#integer-list-pipelines) · [Sum a numeric pipeline](BACKENDS.md#numeric-list-reductions) · [Choose a script from a score](BACKENDS.md#decisions-after-a-reduction) · [Run a query with persistent names](DATA.md#query-programs)

## Rebuild Slang with Slang

From the repository root, use the previous `slang-build` executable and the source tree to build a new toolchain. The installer uses a POSIX shell and standard file utilities. The compiler and generated program run without a Rust host.

```sh
sh tools/rebuild.sh target/front/slang-build target/next --builder
target/next/slangc < examples/law-promises.s > target/promises &&
    chmod +x target/promises && target/promises a b c
```

The program prints `first`, `second`, `third` and `6`. See [direct source to ELF](BACKENDS.md#direct-source-to-elf) for the initial seed and the older compiler upgrade route.

## The line

A line of s is a sentence built and then consumed by a command. Words push onto the line from left to right: a number, a text in braces, a name, the value of a name (`x~`). A command consumes the whole line as its arguments, in order, and the line is empty after it.

```
5 x n
x~ 2 + =~ >
{a b c} xs /l
```

- `5 x n`: `n` takes the line `5 x`, and the name x holds 5.
- `x~ 2 + =~ >`: `+` takes 5 and 2 and writes 7 to the name `=`; `=~` puts 7 on the line, and `>` prints it.
- `{a b c} xs /l`: `/l` takes the text and the name, and the list xs holds a, b and c.

`a b c xs l` appends a, b and c to the list xs: every value before the list name is an entry.

A command word stands for the command wherever it appears. A name that is also a command goes on the line in braces: `5 {r} n` makes the name r hold 5, where `5 r n` runs `r` first.

## Control and accessors

```
12 10 {>>} check high#
high~ {{bright}} {{dim}} guard >
{green} {red} {0} {green} {1} {2} match >
```

[Protected decisions and proxy accessors](CONTROL.md) let a comparison return a value independently of `ow`, select one quotation and bind a getter and setter to a name.

## Lanes

A fork is a line with lanes in it: `⟪a¦b¦c⟫ rest ⨝`. Each lane's line is the line at the fork followed by that lane's beads and then the shared beads after `⟫`. `⟪xs…⟫` is a spread fork, one lane per item of the list xs, each lane's line starting with its item.

A fork is a write log. Each lane writes into a copy of the names as they were at the fork, and its writes are filed under its index. Every lane starts with the yes-flag `ow` as it was at the fork. At the join `⨝` the names are back to their state at the fork and the lanes are held, lane 0 first, until the next fork:

- `collect` puts every lane's line on the line, lane after lane; `xs into` makes the list xs from them.
- `i lane` reads lane i: its line comes back, and its writes are read first until `endlane`.
- `{code} reduce` folds the lanes' lines with code; `{code} lanewise` runs code once in each lane.
- `lanes` is how many there are.

```
{1 2 3 4 5 6 7 8} xs /l
⟪xs…⟫ 2 * =~ 1 + =~ ⨝ ys into ys o l/ o~ >
⟪1¦2¦3⟫ 10 * =~ ⨝ collect >
```

The first fork has a lane for each item of xs; each lane doubles its item and adds one, and `ys into` files the lanes' lines as the list ys, so the line prints 3 5 7 9 11 13 15 17. The second fork's lanes start with 1, 2 and 3, and `collect` prints 10 20 30.

Forks with the same label zip: their lanes pair by index. Forks with different labels multiply. A line with forks mints the plain lines it stands for, one per lane, and the editors show them (F6). BEADS.md is the specification; s5, its 5-bit text encoding, carries the bead marks as codes of their own.

## How a fork runs

The machine runs a fork one of three ways, and the editor labels each fork with the way it ran and how long it took:

- **A vector program.** When the lanes hold numbers and the shared beads are arithmetic, comparisons and conditional writes, the fork is one program over columns of numbers: comparisons are masks, a conditional write is a select. The machine runs it in blocks of 2048 lanes; the compiler to Rust writes it as a kernel over AVX-512, AVX or SSE2 registers, chosen on the machine it runs on. On ARM the kernels are NEON; the lane tests pass on aarch64 under qemu at the NEON and scalar levels, in the machine and compiled. It prints exactly what the lane-by-lane run prints, so it uses no fused multiply-add.
- **Threads.** When the lanes hold code, each lane runs on a thread with a snapshot of the names. The snapshot is kept while nothing is written between forks, and lists of numbers cross to the threads shared, without a copy.
- **One lane at a time.** Everything else.

Measured on this machine (`cargo test --release --test bench_lanes -- --ignored`, and `core/tests/lanes.rs`):

| | |
|---|---|
| a fork over ten million numbers, vector program in the machine | 58 ms |
| the same fork, compiled to Rust | 39–43 ms |
| the same fork, one lane at a time | 9.6 s |
| `into` from that fork | no copy: the list holds the column |
| a thread fork of 3 lanes with a million-item list in scope, after the first | 0.4–0.6 ms |
| a build in the editor (`s3 build`): the program with the runtime's source, first build of a text | 9 s |
| the same, for a program folded whole | 0.4 s |

At each join the editor shows the lane count and the lines of the first 16 lanes, from the machine or from the compiled program.

## Folding

A build runs the program at build time up to the first op that reaches outside the machine: the shell, stdin, files, threads, the network, random numbers, clocks, process identity or the arguments. The binary starts at that op, with what the program printed before it already written and its names, lists, scripts, replacements and line in place, so a program that never reaches outside builds to its output and how it ended. A fork on threads runs one lane at a time during folding, so a lane that reaches outside is met there. `--no-fold` (or the editor's **fold** switch) builds the program as written. `core/tests/fold.rs` runs folded and unfolded builds of the same programs against the machine, with arguments and stdin.

## Where lanes are used

- **The machine and its compiler.** `s3 run`, `s3 build` and `s3 rs` run an s program, build it as one Rust program, or write the Rust. A built program prints how each fork ran when `S_FORKS` is set. `examples/lanes.s` has a fork of each way; `S_FORKS=1 s3 run examples/lanes.s` names the way each ran. `examples/blodra.s` is the cube journey: a state is a `side.way` name, the moves `top left bottom right` (and `A B C D`) are replacements, and `{ABCD} {f} walk show` walks a path from the front and prints the path, the state's four neighbours and the four peeks; `core/tests/blodra.rs` holds it to 300 walks of the JS.
- **The editor at `/`.** The files of a folder in tabs, words coloured as the machine reads them, runs on the machine (Ctrl+Enter) with what each line printed beside it, builds with s3 build, s3 native or s3 bend (Ctrl+Shift+Enter, the menu beside it picks), the pictures a run writes with zoom and a pixel readout, definitions across loaded files and std, uses, completion, the palette, find and replace, arguments and stdin, a console. A fork is a box of rows, one per lane; the minted lines (F6) take edits that go back into the beads; braces are zones with an edge shape per kind. STUDIO.md has every key.
- **The page.** `studio/web/` is s for the page: the machine in JavaScript with lanes and `try`, words that describe a page, and a compiler that writes the page as HTML and CSS. A page that changes carries a script with only the parts of the machine it reaches; the counter's script is 4.7 KB gzipped. `studio/web/README.md` has the rest.
- **The room.** An s file as pages of text in space, flown through first person; F5 runs the file on the same machine, forks included.
- **The worlds studio.** Bricks, spheres, zones and datum cubes, on the same s machine.

```
cargo build --release
./target/release/s3-studio --files ~/s     # the editor on http://127.0.0.1:7333, the room at /room.html, the page at /web/
./target/release/s3 run prog.s             # run an s program
./target/release/s3 build prog.s           # an s program as one Rust program, compiled
./target/release/s3 rs prog.s              # the Rust only
cargo test --release
```

## The room

Every paragraph of a file is a page; W A S D, Space, C fly, Q E roll, the wheel moves in and out along the view and sideways, Tab captures the mouse. Double click a page to edit it in the box below; F5 runs the file and writes what each word printed beside its line; G goes to a definition or into a loaded file, B comes back; F1 lists every key. Where pages stand is kept beside the file as `.name.s.room`, in s. STUDIO.md has the rest.

The standard library, loaded with `std/name.s.` (or everything general with `std/all.s.`):

- `core` — drop dup swap over rot nip tuck clear depth · add sub mul div mod pow neg inc dec abs min max · lt gt le ge eq ne same differ not yes no · call if when unless test and or dip keep bi · times while until
- `line` — the line as an array: gather spill show count · map filter fold foldr scan · rev sum product most least iota til take skip sort · [lsum lproduct lmin lmax](BACKENDS.md#numeric-list-reductions)
- `text` — cat concat glue joinwith quote · words chars lines split len reversed repeat squish · has subst occurs · upper lower · format printf say · records: get set keys
- [csv](DATA.md#csv-documents) — csvload csvcount csvat csvnext csvrewind csverror csvfield csvrow
- [stats](DATA.md#streaming-statistics) — stats lstats statsreset statsadd statsappend statscount statssummary variance samplevariance stddev rms peak
- [mixture](MIXTURE.md) — mix non decide residue dualize unilateral according heresy clone difference discrepancy coincide (opt in with `std/mixture.s.`)
- `math` — frac floor ceil round trunc places · sign clamp within lerp sqrt sq hypot pi · even odd gcd lcm fact fib divisors prime range · mean median · rand dice seed
- [sys](core/std/sys.s) — unixnow unixms monoms processid sysread syswrite sysload sysstore sysappend sysmove sysexit
- [time](core/std/time.s) — utcnow utcparts utcdate unixtime unixdate isoutc isoparse weekday yearday daystart leapyear monthdays tomillis frommillis timeok
- [field](CREATIVE.md#draw-once-use-for-collision-too) — signed distances, capsules, box and circle masks, cutouts, strokes and edge coverage
- [color](CREATIVE.md#work-in-linear-light) — sRGB conversion, linear blending, luminance and RGB bytes
- [dither](CREATIVE.md#dither-a-limited-palette) — ordered grayscale and RGB dithering for limited palettes
- [music](CREATIVE.md#schedule-a-voice) — pitch, beat scheduling, decibels, equal-power pan and gated ADSR
- [media](CREATIVE.md#encode-a-file-in-memory) — PCM16, WAVE and P6 pixmaps. [Beacon](examples/beacon.s) makes a game icon and a pickup sound
- [archive](DATA.md#archives-and-books) — gzip compression, tarballs, ZIP files and EPUB 3 publishing · [make a book and distribute it](examples/book.s)
- [zip](DATA.md#zip-archives) — package text, binary assets and files into deterministic ZIP archives · zipnew ziptext zipadd zipfile zipbytes zipsave zipcount ziperror
- [bytes](DATA.md#byte-strings) — byte powers, reversal, inversion, masked search, histograms, conditional block patches, substring search, slices, little-endian integers, variable-length integers, CRC-32 and conditional file writes
- [integers](DATA.md#exact-word-cubes) — cubeint cubewords · exact unsigned cubes up to 512-bit inputs
- [flatpack](DATA.md#background-packing) — pack committed batches on a worker while editing. Try [explicit control](examples/flatsdb-background.s) or [idle and backlog scheduling](examples/flatsdb-schedule.s)
- [Sparse byte loops](DATA.md#sparse-byte-loops) and [list snapshots](DATA.md#list-snapshots) — resume a table-driven scanner or preserve a list across edits. Try [byte-walk.s](examples/byte-walk.s)
- [flatsearch](DATA.md#multi-pattern-search) — streaming Aho–Corasick queries with binary patterns, key prefixes and overlapping matches. Try [flatsdb-search.s](examples/flatsdb-search.s)
- [flatstage](DATA.md#durable-staging-in-slang) — synced raw batches, [incremental replay](DATA.md#incremental-replay), reader refresh and draft rollback. Try [flatsdb-stage.s](examples/flatsdb-stage.s) or [flatsdb-replay.s](examples/flatsdb-replay.s)
- [flatwrite](DATA.md#direct-point-writes) — flatpoke flatpokeb · flatupdate flatupdateb · guarded replacement, resizing and shared-value edits
- [flatread](DATA.md#direct-point-reads) — read one committed value without loading a workspace
- [flatgem](DATA.md#gematria-ranges) — [persistent index files](DATA.md#saving-a-gematria-index) and [indexed value queries](examples/flatsdb-gem.s) by ordinal, reverse, byte sum and inverse byte sum
- [flatsdb](DATA.md#multi-page-flatsdb-in-slang) — [shared pages and key borrows](DATA.md#shared-pages-and-key-borrows), [cubed ranges](examples/flatsdb-shared.s), [expanded square ranges](examples/flatsdb-square.s), [transformed borrows](examples/flatsdb-views.s), incremental inline edits, [multi-segment reuse](examples/flatsdb-segments.s), multi-level trees, [shared value ranges](examples/flatsdb-packed.s), overflow values, range cursors and recovery across two generations. Try [flatsdb.s](examples/flatsdb.s)
- [flats](DATA.md#a-flatsdb-leaf-in-slang) — ordered text and binary keys, prefix scans, commit and rollback on one [FlatsDB leaf](examples/flats.s)
- [money](core/std/money.s) — moneyparse moneyfmt moneyadd moneysub moneytimes moneyok
- [curve](core/std/curve.s) — range conversion, easing, bounded motion and turns
- [quat](CREATIVE.md#rotate-a-door-or-camera) — axis turns, aiming, orientation blends and local/world transforms. Try [hinge.s](examples/hinge.s)
- [vec3](core/std/vec3.s) — v3dup v3add v3sub v3scale v3dot v3cross v3len2 v3len v3dist2 v3dist v3unit v3lerp v3project v3slide v3reflect v3closest
- [vec](core/std/vec.s) — vdup vadd vsub vscale vperp · vdot vcross vlen2 vlen vdist vunit vlerp · vproject vslide vreflect vclosest
- `check` — expect expectn assert checked: each check prints ok, or what it got against what it wanted, beside its line in the room
- `sh` — pipelines over text lines: cat sh grep grepv sed head tail wc uniq nl shout put >file >>file
- [gem](#gematria-and-factor-chains) — ord red rord gem ords · gpair gprofile vprice cprice · pfactors pfsum digitsum pfstep pfchain pfreport
- `logic`, `datum` — words for the worlds studio

### UTC and Unix timestamps

[time.s](examples/time.s) shows the current UTC time and two fixed examples. Calendar conversion runs in Slang. Only the clock read needs a host or a [direct Linux syscall](BACKENDS.md#system-queries).

```s
std/time.s.
utcnow >
2000 2 29 12 34 56 unixtime >
{2000-02-29T12:34:56Z} isoparse >
-1 isoutc >
```

Both conversions of leap day give `951827696`. The last line prints `1969-12-31T23:59:59Z`. Use integer seconds unless a word explicitly requests milliseconds.

| Input | Word | Result |
|---|---|---|
| Year, month, day | `unixdate` | Midnight UTC in Unix seconds |
| Year, month, day, hour, minute, second | `unixtime` | Unix seconds |
| Seconds | `utcparts` | The six fields in the same order |
| Seconds | `utcdate`, `isoutc` | Date alone or full UTC timestamp |
| Text | `isoparse` | Unix seconds for exactly `YYYY-MM-DDTHH:MM:SSZ` |
| Seconds | `weekday`, `yearday`, `daystart` | Monday 1 through Sunday 7, day 1 through 366, or midnight in seconds |
| Year or year and month | `leapyear`, `monthdays` | Leap flag (1 or 0) or month length |
| Seconds or milliseconds | `tomillis`, `frommillis` | Milliseconds or seconds rounded down, including before 1970 |

The Gregorian rules apply to years 1 through 9999. Use canonical whole numbers for individual fields. Dates outside that range, invalid calendar fields, leap seconds and noncanonical timestamp text return `time-error`. Use `timeok` to test a result without consuming it. Time zones and daylight saving rules are outside this UTC module.

### System calls

`std/sys.s.` provides named operations. `unixnow` and `unixms` read the wall clock. For elapsed time subtract two `monoms` readings in one run. Its origin varies by host. `processid` gives the operating system process ID, or zero in a browser. Clock and process reads always happen at execution time.

`sysread` appends a line without its terminator and updates `eof~`. `syswrite` consumes one value and writes it without a newline. `sysexit` consumes a status. Use `path sysload` for text, `path text sysstore` to create or replace, `path text sysappend` to append and `source destination sysmove` to move a file. These words inherit the host's file access and error handling. The browser uses its virtual files.

### Money in minor units

Use [std/money.s](core/std/money.s) for one currency with two decimal places. Keep amounts in integer minor units between parsing and display. Supply the original decimal text in braces to preserve all digits.

```s
std/money.s.
{0.10} moneyparse {0.20} moneyparse moneyadd moneyfmt >
{12.30} moneyparse 3 moneytimes {1.25} moneyparse moneysub moneyfmt >
```

These print `0.30` and `35.65`. The parser accepts an optional minus, one or more ASCII digits and an optional point followed by one or two digits. Input is limited to 17 characters. Amounts range from −9,999,999,999,999.99 to 9,999,999,999,999.99. Quantities must be whole numbers. The 15-digit minor-unit limit keeps every accepted integer result exact.

Invalid text, excess precision, fractional quantities and overflow return `money-error`. The money operations propagate this value. Use `moneyok` on a result to set `ow` while leaving the value on the line. Check errors before using ordinary arithmetic, which can coerce text to zero. The caller tracks currency. There is no automatic exchange, tax rounding or allocation.

### Gematria and factor chains

Load [std/gem.s](core/std/gem.s) explicitly. Results stay on the line for further arithmetic, searches or display.

```s
std/gem.s.
{Saul vdw} gprofile >   {102 87 189 8874 15 5 60 2} //
360 pfactors >          {2 2 2 3 3 5} //
37 3 pfchain >          {440 176 266 392} //
12 32 pfreport >        {7 3 21 37 10 13} //
```

- `gpair` returns the forward and reverse ordinal sums. `vprice` scores a e o u i y from 1 through 6. `cprice` follows the source table, including 16 for both t and v. Scoring ignores case and nonletters.
- `gprofile` returns forward, reverse, sum, product, signed difference, vowel score, consonant score and word count.
- Use nonnegative decimal integers for `pfactors`, `pfsum`, `digitsum` and `pfstep`. Trial division keeps repeated factors. Zero and one have an empty factor list. A step multiplies the factor sum by the digit sum.
- `n limit pfchain` follows the JavaScript pfR recurrence. First multiply the factor sum of the initial step by the **original** digit sum. Apply `pfstep` thereafter. Stop before repeating a term. The inclusive limit allows up to limit + 1 terms.
- `n limit pfreport` returns the original factor sum, digit sum, initial step, total, total's digit sum and combined digit sums. The total includes the original factor sum and unique chain terms. The initial step is displayed separately.

### Spatial geometry and motion

[Try the motion example](examples/motion3.s) with `s3 examples/motion3.s x x`. Two ticks put the point halfway along the path at `4 2 6`. The heading crosses zero and the velocity slides along a slope.

```s
std/all.s.
1 0 0  0 1 0 v3cross >                {0 0 1} //
3 -4 2  0 2 0 v3reflect >             {3 4 2} //
0 0 0  8 4 12  2 0 4 smoothstep v3lerp >  {4 2 6} //
0.875 0.125 0.5 turnlerp >             {0} //
```

`std/vec3.s.` uses right-handed x y z triples. The words follow the planar conventions below. `v3dist2` compares distances without a square root. A zero vector stays zero under normalization. A zero normal preserves the original velocity on reflection or sliding. Coincident segment endpoints give that endpoint.

`std/curve.s.` uses the following operand order. One turn equals a full rotation.

| Input | Words | Result |
|---|---|---|
| x | `saturate` | Clip to [0, 1] |
| x a b | `unlerp` | Fraction along a to b, including reversed ranges. Equal endpoints give 0 |
| x a b c d | `remap`, `remapclamp` | Convert to c through d, extrapolating or clipping |
| t | `smooth`, `smoother` | Clamped cubic or quintic easing |
| x a b | `smoothstep`, `smootherstep` | Normalize then ease |
| current target step | `approach` | Move at most step toward target. Negative steps hold position |
| phase | `pingpong` | Triangle from 0 to 1 and back each cycle |
| turns | `wrapturn` | Signed rotation in [−0.5, 0.5) |
| from to | `turndelta` | Shortest signed rotation, choosing −0.5 for ties |
| from to t | `turnlerp` | Follow the shortest rotation and wrap to [0, 1) |

### Planar geometry

A vector is two adjacent numbers, x then y. The words consume their operands from the right and preserve earlier values on the line. Import `std/vec.s.` directly or use `std/all.s.`.

```s
std/vec.s.
3 -4  0 2 vreflect >        {3 4    bounce off a horizontal surface} //
3 -4  0 2 vslide >          {3 0    keep only motion along the surface} //
2 4  0 0  5 0 vclosest >    {2 0    nearest point on a segment} //
1 2  3 4  0.5 vlerp >       {2 3    halfway between two points} //
```

`vproject` takes a vector and a direction. `vslide` and `vreflect` take a velocity and a surface normal. The normal can have any ordinary length. A zero direction gives zero projection and leaves velocity unchanged. `vunit` preserves the zero vector. `vclosest` clamps to the endpoints, while `vlerp` allows extrapolation. Use `vlen2` for squared-distance comparisons without a square root.

Docs: `BEADS.md` lanes and s5, `SPEC.md` the language and runtime, `STUDIO.md` the room, the server and the worlds studio, `WORLDS.md` the 0.3 design of the worlds, `HAUL.md` the plan this version of lanes was built from, `BEVY.md` a design for a Bevy studio.

## The worlds studio

A spatial programming system built on s: programs are columns of bricks read bottom to top, quotations are boxes you can walk into, definitions sit on shelves whose height is their generation, and spheres linked by rays carry whole lines between bodies of code. Zones are closures that capture names with Rust's modes.

- `SPEC.md` — the language and runtime
- `STUDIO.md` — the server API and the studio
- `BEVY.md` — the design for a later Bevy studio
- `WORLDS.md` — 0.3: the walkable world, scopes, primitives, multiplayer

```
cargo build --release
./target/release/s3-studio            # the worlds studio on http://127.0.0.1:7333/studio.html
./target/release/s3 run prog.s        # s programs, as s 1.0 ran them
./target/release/s3 run world.json    # a world, headless; thread zones on threads
./target/release/s3 serve 127.0.0.1:7400 world.json
                                      # host a world's net zones and exported gates
./target/release/s3 build world.json  # a world as one Rust program, compiled
./target/release/s3 import prog.s     # an s program as a world
cargo test --release                  # the machine, the s 1.0 corpus, worlds, zones,
                                      # threads, net zones over TCP, scopes, datum cubes
node studio/test/walk.test.mjs        # walking physics
node studio/test/datum.test.mjs       # tiles, rays, level of detail, the gimbal
```

0.3 so far: the grid layer of devices, wires, masts and assemblies beside the sphere layer; the world as s text; windows, themes, the menu and the tutorial; walking with the hotbar; scopes with the logic dialect; datum cubes with the gimbal, their schema as names, and the mutation log.

Crates: `core` (std only: machine, compiler, world, sessions, zones, partitions), `cli` (`s3`), `server` (`s3-studio` and `s3-web`, Salvo). The studio is `studio/` (Three.js, opentype.js, IBM Plex Mono; vendored). Levels are in `levels/`.
