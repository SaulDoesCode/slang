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
| Click the scene, then move the mouse | Capture the pointer and look freely. Escape releases it |
| Drag vertically or Page Up / Down | Look up and down without pointer capture |
| Space or J | Jump while standing. Landing can attract guards |
| C | Toggle crouch to reduce sight range and footstep noise |
| E | Interact with an object ahead, including extinguishing or relighting a brazier |
| R | Switch a nearby brazier between low and high. Each remembers its wick setting |
| 1, then F | Throw one of four coins ahead. The sound attracts nearby guards |
| 2, then F | Toggle the lantern. It raises exposure to maximum. Equipping coins puts it away |
| M, Esc | Open the floor plan or pause |

With the mouse captured, click to use the equipped item. Narrow screens have touch buttons. The map pauses patrols. A question mark means investigation. Break line of sight before suspicion reaches 100%. Darkness still permits detection at close range.

## Crossing the gallery

From the entrance, strafe left two tiles until the stair is straight ahead. Walk east up the sixteen treads, turn right and look down through the railing. The watch can cross underneath, then climb after you. The floor blocks sight and muffles noise. Drop from the open south end to bypass the central patrol. Landing makes noise. The gold strip on the map marks the stair and gallery.

## Room editing and saves

Press **M** to pause and select a map tool. Tap floor tiles to paint stone, carpet (red) or metal (blue). The brazier brush cycles through high, low, extinguished and removed. The pillar brush adds or removes a solid column on an editable tile. It protects actors, objectives and patrol points, and checks connectivity on both sides of the locked door before accepting a new column.

Use **Bookcase** to place a solid shelving unit. Tap it again to remove it and place it elsewhere. Select **Watch I** or **Watch II** to display the numbered patrol. Tap to append a stop or remove an existing one. Keep at least two stops. New stops on the gold bridge use the upper surface.

**Export** downloads a version 2 JSON snapshot. **Import** checks it against the authored layout and loads it into the paused game. Use Save afterward to keep it locally. The previous version 1 slot is separate and incompatible.

**Save** replaces one browser-local slot with the current run, including edits, inventory, movement, light settings, guard targets and investigation timers. Use **Load** on the map to resume after a reload. A new run starts with the authored map. Saves require local storage and the same layout and patrol paths. File storage can depend on the browser and file location. The game reports blocked storage and missing saves.

For source edits, [gloam-archive.s](examples/gloam-archive.s) outputs fifteen 19-character rows followed by two patrols of alternating x and y coordinates. Rebuild after changing it. The editor and mesh assume the existing dimensions, western seal, northeast vault doorway and bell location.

## Hearing and synthesis

The [eight patches](examples/gloam-voices.s) use the [Slang sound bench format](ECHO.md#programming-a-voice). The build renders each clip once. Player steps, landings and thrown coins create sound events even with audio muted. The watch also makes footsteps, pitched down so the player can distinguish them. A guard does not investigate another guard's steps.

[Propagation](studio/web/gloam/world.js) measures distance, listener bearing and intervening cells. A closed door transmits 32% and a stone cell 18% of direct amplitude. For nearby obstructed sounds, a single bend through an open cell may carry a stronger signal. Transmission scales hearing radius and feeds the player's gain and low-pass cutoff. Carpet scales step radius by 0.42, stone by 1 and metal by 1.45. These are game parameters. The [mixer](studio/web/gloam/audio.js) uses stereo panning at emission time. It does not model reverberation or continuous moving sources.

The browser test writes `target/gloam/archive.wav`. Each second demonstrates a different condition, in order of carpet, stone, metal, metal behind the closed door, the same sound through the open door, then coins on the left and right.

## Geometry and lighting

The [Slang gallery](examples/gloam-gallery.s) supplies tread and platform geometry for the 2.4 m high crossing. The [level rules](studio/web/gloam/levels.js) distinguish the upper and lower surfaces at the same horizontal coordinates. The west landing connects patrol routes between floors. Sight rays sample the staircase and deck. A dropped player retains altitude while gravity takes over.

The [mesh renderer](studio/web/gloam/hall.js) uses a 960 × 540 WebGPU or [WebGL2](studio/web/gloam/webgl.js) surface. It batches the room and actors in one indexed draw. The [software renderer](studio/web/gloam/software.js) rasterizes the same triangles at 480 × 270 with perspective-correct texture coordinates, near-plane clipping and a depth buffer. To test a fallback, append `#gl` or `#cpu` to the page address before opening it.

Guards and braziers have [modeled geometry](studio/web/gloam/models.js). Flames and pickups still use textured quads. The scene combines blue upper windows, a cached fire grid, a portable lantern and distance fog. The gallery is a specific two-level route. The editor works with that layout and does not yet create arbitrary stacked rooms.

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

1. Move route selection into Slang and compare paths and timings against Rust on both floors.
2. Add directional shadowing, articulated guard motion and modeled equipment. Measure frame times and upload traffic on physical GPUs.
3. Author additional stacked spaces and connections as Slang data rather than fixed landing coordinates.
