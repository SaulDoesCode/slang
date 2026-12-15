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
| C | Toggle crouch to reduce sight range and footstep noise |
| E | Interact with an object ahead, including extinguishing or relighting a brazier |
| R | Switch a nearby brazier between low and high. Each remembers its wick setting |
| 1, then Space | Throw one of four coins ahead. The sound attracts nearby guards |
| 2, then Space | Toggle the lantern. It raises exposure to maximum. Equipping coins puts it away |
| M, Esc | Open the floor plan or pause |

Narrow screens have touch buttons. The map pauses patrols. A question mark means investigation. Break line of sight before suspicion reaches 100%. Darkness still permits detection at close range.

## What Slang runs

* [Perception](examples/gloam-senses.s) generates 32 records at build time. Each combines a stance and a light level with sight distance, suspicion gain and hearing radius. The browser indexes this table every simulation tick.
* [Flame lanes](examples/gloam-fire.s) pack four 32-pixel frames into a 128-column scanline. The build emits WGSL and a CPU module. The game uses the compiled CPU function to paint 16 reusable frames on startup. The test compares 1,536 RGB values against the Slang machine.
* [Triangle audio](examples/echo-tone.s) supplies one 48 kHz clip. Web Audio varies rate and gain per event. Sound propagation for AI currently uses distance alone.

[World logic](studio/web/gloam/world.js) runs in JavaScript at 30 Hz. Patrols use a grid search with cached next steps and remember the last observed position. [Rendering](studio/web/gloam/render.js) uses a 480 × 270 software raycaster with textured floor and ceiling, depth-clipped sprites and a cached light field. This is 2.5D with fixed-height walls and horizontal aiming. Props are passable. The simulation samples exposure at the player and the renderer approximates the same fires on an eighth-tile grid.

[Replay](tools/check_gloam.mjs) tests the locked door, bright and dim light, detection and escape with both guards active. It sets heading directly and moves through the regular collision and perception code. From the same checkpoint in the south gallery, continuing west leads to capture. A northward coin toss allows escape at tick 1,186.

## Next builds

1. **Hearing and synthesis.** Give stone, carpet and metal distinct Slang envelopes and filters. Compute occlusion through doorways once per sound event. Drive stereo playback and guard investigation from the same event. Test an open and closed door against the same footstep recording.
2. **Editable rooms.** Move object properties, patrol paths and interactions into Slang world data. Add persistent room edits, solid movable props and saveable guard memory. Replay a snapshot through both endings.
3. **Full 3D.** Keep the floor plan as a fixture. Generate indexed meshes for arches and stairs, add vertical look, height-aware collisions and sight rays, then test a balcony above a crossing patrol. Compare WebGPU frame time and upload bytes against the software baseline on the same route.
4. **Native parity.** Move the perception update and path choices into Slang. Compare tick traces, allocations and warm timings with equivalent Rust before selecting optimizations.
