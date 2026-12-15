# Gloam · The Bell Archive

An original single-player stealth mission. Enter from the west, find the brass key in the north gallery, unlock the northeast vault and bring the choir bell back to the western seal.

## Play offline

From the repository root with Rust and Node installed, run these commands.

```sh
cargo build --locked --release --workspace
npm ci --prefix studio/web
node studio/web/gloam/build.mjs
node tools/check_gloam.mjs
```

Open `target/gloam/gloam.html` directly. The single file includes the art, sound and simulation. For the optional browser check, install Python Playwright with Chromium and run `python3 studio/web/test/gloam.py`. Set `CHROMIUM` to use an existing browser binary.

| Control | Action |
| --- | --- |
| WASD, left/right arrows or drag | Move, strafe and turn |
| Drag vertically or Page Up / Down | Look up and down |
| J | Jump while standing. Landing can attract guards |
| C | Toggle crouch to reduce sight range and footstep noise |
| E | Interact with an object ahead, including extinguishing or relighting a brazier |
| R | Switch a nearby brazier between low and high. Each remembers its wick setting |
| 1, then Space | Throw one of four coins ahead. The sound attracts nearby guards |
| 2, then Space | Toggle the lantern. It raises exposure to maximum. Equipping coins puts it away |
| M, Esc | Open the floor plan or pause |

Narrow screens have touch buttons. The map pauses patrols. A question mark means investigation. Break line of sight before suspicion reaches 100%. Darkness still permits detection at close range.

## Room editing and saves

Press **M** to pause and select a map tool. Tap floor tiles to paint stone, carpet (red) or metal (blue). The brazier brush cycles through high, low, extinguished and removed. The pillar brush adds or removes a solid column on an editable tile. It protects actors, objectives and patrol points, and checks connectivity on both sides of the locked door before accepting a new column.

**Save** replaces one browser-local slot with the current run, including edits, inventory, movement, light settings, guard targets and investigation timers. Use **Load** on the map to resume after a reload. A new run starts with the authored map. Saves require local storage and the same layout and patrol paths. File storage can depend on the browser and file location. The game reports blocked storage and missing saves.

For source edits, [gloam-archive.s](examples/gloam-archive.s) outputs fifteen 19-character rows followed by two patrols of alternating x and y coordinates. Rebuild after changing it. The editor and mesh assume the existing dimensions, western seal, northeast vault doorway and bell location.

## Hearing and synthesis

The [eight patches](examples/gloam-voices.s) use the [Slang sound bench format](ECHO.md#programming-a-voice). The build renders each clip once. Player steps, landings and thrown coins create sound events even with audio muted. The watch also makes footsteps, pitched down so the player can distinguish them. A guard does not investigate another guard's steps.

[Propagation](studio/web/gloam/world.js) measures distance, listener bearing and intervening cells. A closed door transmits 32% and a stone cell 18% of direct amplitude. For nearby obstructed sounds, a single bend through an open cell may carry a stronger signal. Transmission scales hearing radius and feeds the player's gain and low-pass cutoff. Carpet scales step radius by 0.42, stone by 1 and metal by 1.45. These are game parameters. The [mixer](studio/web/gloam/audio.js) uses stereo panning at emission time. It does not model reverberation or continuous moving sources.

The browser test writes `target/gloam/archive.wav`. Each second demonstrates a different condition, in order of carpet, stone, metal, metal behind the closed door, the same sound through the open door, then coins on the left and right.

## Geometry and lighting

The [WebGPU renderer](studio/web/gloam/hall.js) submits one indexed draw at 480 × 270. Static geometry includes floors, walls, ceilings, vaulted ribs and four steps up to the south gallery. Dynamic quads use the same depth buffer for sprites and [Slang flames](examples/gloam-fire.s). The [lighting shader](studio/web/gloam/hall.wgsl) combines a cached, occlusion-tested fire grid with surface orientation, a moving lantern and distance fog. The mesh refreshes after edits, door changes or a restored run. Switching a brazier refreshes the fire grid.

The player climbs stairs automatically. Jump height follows a fixed 30 Hz update, with floor and ceiling constraints. The level still uses a single walkable height at each horizontal location. Props and guards use camera-facing art, and visibility checks use the grid for walls. The [software fallback](studio/web/gloam/render.js) approximates pitch and jumping with a shifted horizon and eye height. It keeps the original flat raycast halls when a GPU is unavailable or lost.

## Simulation and checks

[Perception](examples/gloam-senses.s) supplies 32 light and stance combinations. [Suspicion](examples/gloam-alert.s) updates the score for each guard each tick via the compiler's generated CPU function. The game passes the previous score, exposure and close-contact flag. Path search, movement and sound propagation still run in JavaScript.

[Replay](tools/check_gloam.mjs) checks materials, door transmission, map edits, jumping, saved guard memory and the two outcomes from one restored checkpoint. Walking west leads to discovery. Tossing a coin north first allows escape at tick 1,186. The replay sets heading directly.

Run `python3 -B tools/parity/gloam.py` with Rust and llvmlite to link the actual Slang LLVM map into a [Rust timing harness](tools/parity/gloam.rs). All 70,278 combinations of score, exposure and close contact matched. One local run measured these median nanoseconds per batch over eleven timed trials after warmup.

| Scores per call | Slang LLVM | Rust |
| ---: | ---: | ---: |
| 2 | 4.99 | 4.80 |
| 64 | 8.17 | 7.15 |
| 4,096 | 422.76 | 419.49 |

The synthetic trace shares one exposure per batch. These numbers isolate the compiled update and call overhead. They exclude browser execution, pathfinding, rendering and allocation. Repeat on physical hardware before drawing performance conclusions.

## Next builds

1. Add height-aware sight rays and stacked walkable surfaces. Test a balcony above a crossing guard.
2. Expose furniture collision and patrol edits in the map editor. Add portable save export and import.
3. Port navigation choices to Slang, compare whole replay traces with Rust and measure actual frame times and upload traffic on physical GPUs.
