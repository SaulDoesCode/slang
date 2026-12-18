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
| Enter, Resume or Test on desktop | Capture the mouse for free look. Left click uses the equipped item |
| Drag vertically or Page Up / Down | Look up and down without pointer capture |
| Shift | Hold to accelerate into a louder sprint |
| Q | Grip or release a marked face. From the top, grip to descend |
| W / S while gripping | Climb up or down. Release both to hang |
| A / D on rope | Pump sideways. Press Space to leap with your current swing velocity |
| Space or J | Jump, mantle a reachable lip or push off mid-climb. Hard landings carry farther |
| C | Toggle crouch to reduce sight range and footstep noise |
| E | Interact with an object ahead, including extinguishing or relighting a brazier |
| R | Switch a nearby brazier between low and high. Each remembers its wick setting |
| 1, then F | Throw one of four coins ahead. The sound attracts nearby guards |
| 2, then F | Toggle the lantern. It raises exposure to maximum. Equipping coins puts it away |
| M, Esc | Open the floor plan or pause |

Escape, loss of capture and switching windows pause play. M releases the pointer for editing. Returning to play requests capture again. If the browser refuses, drag to look and click the scene to retry. Narrow screens keep touch buttons and skip automatic capture. The map pauses patrols. A question mark means investigation. Break line of sight before suspicion reaches 100%. Darkness still permits detection at close range.

## Try the climbing route

At the entrance, strafe left one tile, turn around and face the oak ladder. Press **Q** and hold **W** until you pull over the lip. Turn right and walk along the top toward the rope. Press **Q**, then hold **S** to descend. To practice safely, open **M**, select **Test start**, tap the square immediately right of the ladder and press **Playtest**. The camera faces the marked climb automatically. Press **M** to recover the draft, even if the watch catches you.

Ladders are fast and audible. Rope is quieter and sways. Rough walls climb more slowly. A ledge needs a lip reachable from 1.8 m above your feet. Jump and press **Q** near the apex for the 2.4 m lip. The approach tile must be clear. Only the marked side takes a grip. The watch investigates from the ground and can still see you above cover.

[Course](examples/gloam-course.s) places the four pieces. [Traversal](examples/gloam-traverse.s) evaluates grip travel, elevation, pull-over motion and rope sway. [Motion](examples/gloam-motion.s) controls horizontal speed, sprint acceleration and limited steering in flight. The host checks the facing direction, clearance, footholds and physical contacts.

## The west loft

Climb the west rope and keep going north across the oak floor. From above, look east along the north passage toward the key. You can also walk underneath. The slab blocks sight, limits jump height and muffles sound. A lamp exposes the player on connected floor tiles at its own elevation. Guards can investigate below the loft. Their upstairs patrols still use the original gallery.

To try a swing, grip the rope from the east, climb partway, hold A to swing south, then press Space while moving to leap. A wall or the floor edge on the north side limits the return arc. The [Slang swing rule](examples/gloam-swing.s) integrates lateral motion at 30 Hz with drag and a length-dependent restoring force. The host constrains the arc, checks obstacles and draws the taut section and hanging tail. This is a single-plane pendulum. The rope returns to rest on release.

## Crossing the gallery

From the entrance, strafe left two tiles until the stair is straight ahead. Walk east up the sixteen treads, turn right and look down through the railing. The watch can cross underneath, then climb after you. The floor blocks sight and muffles noise. Drop from the open south end to bypass the central patrol. Landing makes noise. The gold strip on the map marks the stair and gallery.

## Room editing and saves

Press **M** to pause and open **Room workshop**. The workshop edits the existing 19 × 15 archive. Objective positions, the gallery and the outer shell are fixed.

The workshop opens in a 3D cutaway. Drag to orbit, Shift-drag to pan, scroll to zoom and use **Reset** to recenter. With a brush active, right-drag to orbit or select **Orbit** or **Pan**. Select that button again to resume placing. **Plan** switches to the overhead view.

Point at a rendered surface to see the snapped cell and height. **R** turns the approach side. Alt-click copies a piece into the brush. Ctrl-drag moves a piece or loft, including its lamp, in one undo step. Blocked destinations preserve the original. Use **Ground only** to reach under a loft. **Test start** picks the visible layer in 3D.

Select a swatch to adjust **Light**, **Contrast**, **Warmth**, **Grain** and **Repeat** for every surface using that swatch. The [Slang channel calculation](examples/gloam-finish.s) runs when generating the texture. The editor and all three game renderers use the same recipe. **Reset finish** restores that swatch. Save or export to keep the adjustments.

Use **Loft** to drag out an upper room or walkway at 2.4 or 3 m. Connect it to the top of a matching climbable piece. Keep the approach tile free. **Loft light** toggles a lamp, and **Cut loft** removes the upper tile while preserving the floor below. In Plan view, cyan stripes identify overhead floors and a gold diamond marks a lamp. Select **Test start**, tap a striped tile once to start upstairs or twice to start below, then choose **Playtest**. M restores the draft.

The [Slang loft plan](examples/gloam-lofts.s) supplies variable-size rectangles inside the archive. Each has a tile origin, width, depth, absolute elevation, material and a lamp position relative to the origin. [Layer selection](examples/gloam-layer.s) decides whether the player can step onto a slab, pass beneath it or must stop. One suspended floor fits above each ground tile. The editor checks head clearance and protects climb approaches. It allows disconnected platforms for jump routes.

1. Choose **Ladder**, **Rope**, **Ledge**, **Climb wall** or **Block**. Set height and face. The preview shows the approach side. Place a piece on the map. Its arrow points to the approach tile. Adjacent pieces can form a continuous elevated walk. Blocks have no grip.
2. Select a finish before placing, or choose **Texture** and paint existing pieces, floors or masonry. **Shuffle finishes** changes all pieces and painted tiles. Floor sounds are set separately. Drag to paint a stroke with texture, block, floor or eraser tools.
3. Use **Undo** and **Redo** for up to 50 strokes per editing session. **Test start** and **Playtest** run a temporary copy. **M** restores the draft and its undo history. **Back** applies edits to the current game. Save or export to keep them across runs.
4. The workshop allows 48 modular pieces, one per tile. It reserves the stairs, gallery, actors, objectives and patrol stops. Keep the arrow side clear of geometry and braziers. A block can serve as a jump target. Wall grips, ropes and ladders attach to their own supporting blocks.

Use the **Tool** menu for the other brushes. Tap floor tiles to paint stone, carpet (red) or metal (blue). The brazier brush cycles through high, low, extinguished and removed. The pillar brush adds or removes a solid column on an editable tile. It protects actors, objectives and patrol points, and checks connectivity on both sides of the locked door before accepting a new column.

Use **Bookcase** to place a solid shelving unit. Tap it again to remove it and place it elsewhere. Select **Watch I** or **Watch II** to display the numbered patrol. Tap to append a stop or remove an existing one. Keep at least two stops. New stops on the gold bridge use the upper surface.

**Export** downloads a version 2 JSON snapshot. **Import** checks it against the authored layout and loads it into the paused game. Use Save afterward to keep it locally. Older version 2 saves load without added pieces. Climb progress and velocity survive saving. The previous version 1 slot is separate and incompatible.

**Save** replaces one browser-local slot with the current run, including edits, inventory, movement, light settings, guard targets and investigation timers. Use **Load** on the map to resume after a reload. A new run starts with the authored map. Saves require local storage and the same layout and patrol paths. File storage can depend on the browser and file location. The game reports blocked storage and missing saves.

For source edits, [gloam-archive.s](examples/gloam-archive.s) outputs fifteen 19-character rows followed by two patrols of alternating x and y coordinates. Rebuild after changing it. The editor and mesh assume the existing dimensions, western seal, northeast vault doorway and bell location.

## Hearing and synthesis

The [eight patches](examples/gloam-voices.s) use the [Slang sound bench format](ECHO.md#programming-a-voice). The build renders each clip once. Player steps, landings and thrown coins create sound events even with audio muted. The watch also makes footsteps, pitched down so the player can distinguish them. A guard does not investigate another guard's steps.

[Propagation](studio/web/gloam/world.js) measures distance, listener bearing and intervening cells. A closed door transmits 32% and a stone cell 18% of direct amplitude. For nearby obstructed sounds, a single bend through an open cell may carry a stronger signal. Transmission scales hearing radius and feeds the player's gain and low-pass cutoff. Carpet scales step radius by 0.42, stone by 1 and metal by 1.45. These are game parameters. The [mixer](studio/web/gloam/audio.js) uses stereo panning at emission time. It does not model reverberation or continuous moving sources.

The browser test writes `target/gloam/archive.wav`. Each second demonstrates a different condition, in order of carpet, stone, metal, metal behind the closed door, the same sound through the open door, then coins on the left and right.

## Geometry and lighting

The [Slang gallery](examples/gloam-gallery.s) supplies tread and platform geometry for the 2.4 m high crossing. The [level rules](studio/web/gloam/levels.js) distinguish the upper and lower surfaces at the same horizontal coordinates. The west landing connects patrol routes between floors. Sight rays sample the staircase and deck. A dropped player retains altitude while gravity takes over.

The [mesh renderer](studio/web/gloam/hall.js) uses a 960 × 540 WebGPU or [WebGL2](studio/web/gloam/webgl.js) surface. It batches the room and actors in one indexed draw. The [software renderer](studio/web/gloam/software.js) rasterizes the same triangles at 480 × 270 with perspective-correct texture coordinates, near-plane clipping and a depth buffer. To test a fallback, append `#gl` or `#cpu` to the page address before opening it.

Edit [gloam-forms.s](examples/gloam-forms.s) to reshape the bell, plinth, watchmen and braziers. Each row describes a tapered ring in millimeters and its glow percentage. [Gait](examples/gloam-gait.s) drives legs, arms, shoulders and lantern from distance traveled. Flames, key and thrown coin still use textured quads.

[Projected shadows](examples/gloam-shadow.s) lower exposure behind guards on the flat ground floor. The renderer shades the strongest cached fire at each eighth-tile. Gameplay checks each fire separately so a second light can still expose you. This approximation omits elevated shadows and uses a shared horizontal light grid across levels.

## Simulation and checks

[Actions](examples/gloam-actions.s) runs on the browser's Slang machine per button press. It receives the nearby object and inventory, then returns updated inventory, a command, sound and message. For example, try a locked door with no key.

```sh
target/release/s3 run examples/gloam-actions.s e D 1 0 0 0 4 0 0 0
```

The build compiles fifteen numeric maps through [lane-js](BACKENDS.md#scalar-javascript). To change gameplay, edit the relevant source and rebuild.

| Behavior | Slang sources |
| --- | --- |
| Exposure and perception | [fire distance](examples/gloam-exposure.s), [stance](examples/gloam-senses.s), [sight cone](examples/gloam-sight.s), [suspicion](examples/gloam-alert.s) |
| Patrol, pursuit and search | [watch decisions](examples/gloam-watch.s), [floor transitions](examples/gloam-route.s), [shortest direction](examples/gloam-path.s) |
| Sound and traversal | [hearing](examples/gloam-hearing.s), [gain and cutoff](examples/gloam-mix.s), [jump clearance](examples/gloam-jump.s) |

JavaScript owns the tick loop, collision and ray tests, propagation geometry, rendering and saves. It builds a reverse distance field per guard when the destination cell, door or room revision changes. Slang chooses the next neighbor with stable tie breaking. The gallery still has one fixed connection.

[Replay](tools/check_gloam.mjs) checks materials, door transmission, map edits, jumping, saved guard memory and the two outcomes from one restored checkpoint. Walking west leads to discovery. Tossing a coin north first allows escape at tick 1,186. The replay sets heading directly.

Run `python3 -B tools/parity/gloam.py` with Rust and llvmlite to link three Slang LLVM maps into a [Rust harness](tools/parity/gloam.rs). The checks cover 110,808 neighbor choices, 243 floor transitions and 70,278 suspicion updates. One virtual machine run measured median nanoseconds per batch over eleven timed trials after warmup.

| Batch | Slang LLVM | Rust |
| --- | ---: | ---: |
| Two neighbor choices including input setup | 38.72 | 46.05 |
| Two suspicion scores | 20.94 | 22.36 |
| 64 scores | 37.62 | 25.33 |
| 4,096 scores | 1,577.01 | 1,282.52 |

Suspicion shares one exposure per batch. These timings exclude building distance fields, browser execution and rendering.

## Geometry costs

Run `node tools/parity/gloam_mesh.mjs` after building. This compares generating the stationary brazier and bell geometry every frame with keeping it in the static mesh. Both paths generate the two animated guards. The harness excludes floor geometry, camera-facing sprites, swinging ropes, driver calls and rasterization.

For the default room, the measured subset drops from 4,328 vertices (155,808 bytes) to 1,328 (47,808 bytes) per steady frame. A local run measured 807 and 238 microseconds respectively, using the median of seven batches after warmup. Circle coordinates and normals are also reused. Room edits, flame changes, bell pickup, entering or leaving a rope and opening the door refresh the static mesh. These numbers measure CPU geometry generation and vertex data volume. Whole-game frame rate requires a separate measurement.

## Windows desktop plan

1. Package the offline game in a small Windows 10 x64 launcher using the installed WebView2 runtime. Use a fixed local origin for saves and bundle all assets. Keep the single HTML build available for testing without an installer. No local server or remote content is required. Check runtime availability at launch and offer the browser build when missing.
2. Keep one owner for relative mouse input. Begin with the browser lock path. Test Escape, Alt+Tab, switching monitors, display scaling, repeated editor tests and windowed/fullscreen transitions. If the host needs raw input, expose relative deltas and focus changes to the same controls and disable browser capture while native input is active.
3. Add a backend selector and portable diagnostics for adapter, frame times, resolution and input state. Test WebGPU, WebGL2 and CPU at 720p on older integrated graphics. Compare median and slowest-percentile frame times on a physical GPU. Verify offline startup, audio, save migration through JSON export/import, editor round trips and cursor release on exit.
4. Keep game logic and asset generation portable in Slang. Replace the launcher incrementally as standalone Slang gains windowing, input, audio and GPU bindings. Require matching replay traces before switching the default desktop backend.

## Planned interaction, inventory and native saves

These features are design targets. The current browser build still uses browser storage and JSON import/export.

### Hold and drag a door

Aim at the handle or leaf within reach and hold Interact. Capture the contact point in door-local coordinates. While held, route relative mouse motion to the hinge and keep the camera steady. Project the motion onto the contact point’s screen-space tangent, updating the projection as the door swings. Pull toward the player or push away from either side. Limit leverage near the hinge. Release to resume looking without a camera jump. Let the player ease a door open by a crack, hold it there to peek or shove it open quickly.

- Sweep the leaf against the frame, player, guards and movable props. Clamp the angle at contact and stop pulling when reach or sight is lost. Cancel grip on pause, capture loss or editor entry.
- Use angular speed and impacts to drive creaks, latch sounds and guard hearing. Let the opening affect lines of sight, transmitted light and acoustic occlusion. A locked door can rattle without opening.
- Expose hinge side, allowed arc, latch, lock, damping and starting angle in the 3D editor. Keep tap-to-toggle and keyboard controls as alternatives. Test approach from both sides, obstructed swings, quiet peeking and a save halfway through a swing.

### Pack equipment into a grid

Use a spatial inventory inspired by the original Deus Ex. Each item instance occupies a rectangle of cells. A 1 × 1 key can fit beside a 2 × 3 lantern where a 1 × 4 tool cannot. Give the pack a configurable width and height. Show the proposed footprint during drag, mark blocked cells and permit rotation only for items that support it. Offer keyboard placement and a deterministic first-fit option.

Define footprints, stack limits and equip slots in the editor. Track equipped items by instance ID so equipping never duplicates an item or frees its occupied cells. Reject overlaps and out-of-bounds placements. A failed pickup leaves the object in the room. Save position, orientation, quantity, durability and equipped references together. Test a fragmented pack, a full pack and dropping then recovering a unique object.

### One FlatsDB format for editor and game

Use Slang for a versioned storage module shared by the desktop game and the 3D editor. Give levels, revisions, objects and items stable IDs. Use separate key prefixes for level definitions, assets, editor drafts and play slots. Split large assets into bounded chunks. Keep a manifest of chunk lengths and checksums. Measure capacity against FlatsDB's current page limits before committing to a room size.

1. Save a draft and its edited geometry, materials, doors, item templates and spawn points in one transaction. Publishing creates an immutable level revision. A playtest starts from the draft in a disposable slot and cannot overwrite the author's room.
2. Pin each play slot to a published revision. Commit player pose, door angles and velocities, guards, object changes, inventory layout and equipment together. Clear transient mouse grips on load. Validate references and occupied cells before installing the restored state.
3. Preserve revisions and asset chunks referenced by saves or rollback generations. Migrate old schemas into a fresh checkpoint. Keep JSON for interchange. Test editor save → restart → publish → play → save → restart → resume, then repeat after a level edit, an interrupted write and an incompatible schema.

## Next builds

1. Add editable stair modules. Extend upper-floor navigation to guards through multiple stair connections and support resizing the archive boundary.
2. Move movement resolution and guard memory into Slang and compare complete patrol traces against Rust.
3. Measure frame times and shadow grid uploads on physical GPUs.
