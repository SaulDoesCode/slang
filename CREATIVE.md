# Making game assets in Slang

Run `s3 run examples/creative.s` for the in-memory example. To make files, run `s3 run examples/beacon.s` in a writable directory with fresh output names. [Beacon](examples/beacon.s) draws a 64 × 64 brass glyph and synthesizes a 300 ms pickup sound. Each output uses exclusive creation. If one path exists, the other can still be created. The two writes are independent.

Import only the modules you need. The modules are written in Slang and available in the CLI and page library. File publication uses the CLI. The examples run on the machine. They have no real-time, GPU or strict standalone performance guarantee.

After a release build run `python3 tools/check_beacon.py target/release/s3`. This checks every pixel, compares each PCM sample to an independent calculation within one quantization step and retries with existing output files. `s3 native --strict examples/creative.s` currently rejects an unresolved line length in the standard conditional. Use `s3 run` for the examples.

## Repeated shapes and Truchet tiles

Run `s3 run examples/truchet.s` from a writable directory with a fresh
`truchet.ppm` name. The [print](examples/truchet.s) draws a 96 × 96 image.
Change `37 seed#` to reroute the curves. Each tile connects the same four edge
midpoints, so either orientation meets the next tile.

Import `std/field.s.` to use these words. Each axis produces two values.
The cell number is on top, ready to save or feed to `cellnoise`.

| Input and word | Result |
| --- | --- |
| `x period tileaxis` | Local coordinate and nearest cell number. Halfway points go to the higher cell. |
| `x period mirroraxis` | Same pair with the local coordinate reflected in odd cells. |
| `x y halfWidth halfHeight radius sdroundbox` | Rounded rectangle distance. Radius is clipped to the smaller nonnegative half size. The outside dimensions stay fixed. |
| `a b width sdblend` | Smooth union. When the distances differ by at least the width, or the width is nonpositive, returns their minimum. |

Both axis words use the magnitude of the period. Zero gives the original
coordinate and cell zero. For a repeated row of rounded rectangles, keep
the coordinate and save the cell for later shading.

```s
std/field.s.
18 16 tileaxis column@ 0 5 3 1 sdroundbox 1 sdcover >
```

This samples two units to the right of the center of column one. Coverage is 1.
Smooth unions can expand a silhouette by up to a quarter of the blend width.

## Generative textures and music

Run `s3 run examples/tidelands.s` in a writable directory. [Tidelands](examples/tidelands.s) uses one seed to draw a 96 × 96 periodic relief map and synthesize a melody against a second rhythm. It writes `tidelands.ppm` and `tidelands.wav` with exclusive creation. Move existing outputs before rerunning. Change `37 key#` to vary the texture and tune together.

Import `std/noise.s.` and `std/sequence.s.` separately or use `std/all.s.`. Both modules are written in Slang. Sampling in a different order gives the same values and leaves the random generator alone.

### Fields and motion

| Input and word | Result |
| --- | --- |
| `x y seed cellnoise` | A repeatable value in [0, 1) for the cell containing the point |
| `time seed noise1` | Smooth control signal for pitch, camera drift or light intensity |
| `x y seed noise2` | Smooth value noise with quintic interpolation |
| `x y columns rows seed tilenoise` | Same interpolation with independent horizontal and vertical periods |
| `x y columns rows seed octaves tilefbm` | Normalized sum of 1–12 layers. Each doubles the frequency, halves the amplitude and advances the seed |
| `x y columns rows seed strength tilewarp` | Two displaced coordinates. Strength sets the maximum displacement per axis in cells |
| `value ridge` | Fold a unit interval into a peak at 0.5 |

Coordinates are in cells. For a seamless texture sample pixel centers across one period. For example, a width of 96 pixels across four cells puts pixel 0 at 0.5 / 24 and pixel 95 at 95.5 / 24. The warp repeats its displacement, so feed its two outputs to a field with the same periods. Dimensions round down with a minimum of one. Seeds round down and repeat every 65,519. The underlying lattice also repeats after 65,519 cells. The mixer uses integer arithmetic representable in binary64.

```s
std/noise.s.
0.25 -1.75 4 5 17 0.6 tilewarp 4 5 17 4 tilefbm ridge >
4.25  3.25 4 5 17 0.6 tilewarp 4 5 17 4 tilefbm ridge >
```

### Steps and pitches

| Input and word | Result |
| --- | --- |
| `step pulses steps rotation pulseat` | 1 on a Euclidean rhythm hit, 0 on a rest. Positive rotation delays the pattern |
| `step size stride cyclestep` | Wrapped index. Negative strides run backward |
| `step beatsPerStep swing swingbeat` | Absolute beat. Swing from −1 to 1 shifts odd steps by a fraction of one step |
| `degree root list scalenote` | MIDI note from a list of semitone offsets. Each wrap changes pitch by one octave. Empty lists return 0 with `ow` clear |

Steps and degrees are zero-based and round down. Pulse counts clamp to the cycle length. Cycle lengths have a minimum of one. Use absolute beats with `beatframe` to avoid accumulating rounding errors.

```s
std/sequence.s. std/music.s.
0 2 3 7 10 pentatonic \l
-1 60 pentatonic scalenote notehz >
3 0.25 0.25 swingbeat 100 48000 beatframe >
```

## Rotate a door or camera

Import `std/quat.s.` or `std/all.s.`. A quaternion occupies four adjacent values in right-handed x y z w order. Earlier values stay on the line. Angles use turns, so 0.25 means 90 degrees.

```
std/quat.s.
2 0 0  10 0 5  0 1 0 0.25 qturn qtransform >
```

The [door handle](examples/hinge.s) starts two units along local X. Turning around Y swings it toward negative Z. Adding the hinge position gives world point `10 0 3`.

| Input and word | Result |
| --- | --- |
| `qidentity`, `q qdup` | Create an identity rotation or duplicate a quaternion |
| `axis turns qturn` | Normalize the axis and construct the rotation |
| `fromDirection toDirection qbetween` | Aim along the shortest arc. Opposite directions use a perpendicular axis |
| `a b qmul` | Compose rotations, applying b first |
| `q qunit`, `q qconj` | Normalize or conjugate. Conjugation undoes a unit rotation |
| `a b qdot`, `a b t qnlerp` | Compute the dot product or blend along the shorter arc with t clamped to 0…1 |
| `point q qrotate`, `point q qrotateunit` | Rotate a vector. Use the second form in loops with an already normalized quaternion |
| `point translation q qtransform`, `point translation q quntransform` | Convert a point from local to world coordinates or back |

A zero axis, zero direction or zero quaternion to normalize gives identity. Normalized linear blending can vary angular speed. Use ordinary finite scene coordinates. Squared lengths can overflow or underflow for extreme inputs.

## Draw once, use for collision too

```
std/field.s.
std/color.s.
18 25 42 rgblinear
241 176 67 rgblinear
3 4 5 sdcircle 1 sdcover rgbmix rgbhex >
```

The point (3, 4) lies on the rim. Half coverage gives `b28238`. Test the distance before converting to coverage for game logic. A circular player of radius 2 touches a solid field when the distance to the center is at most 2. For motion, take a swept test separately. Sampling only at the destination can miss a thin wall.

| Input and word | Result |
| --- | --- |
| `x y radius sdcircle` | Distance from a circle centered at the origin |
| `x y halfWidth halfHeight sdbox` | Distance from a centered axis-aligned box, including Euclidean distance beyond corners |
| `x y ax ay bx by radius sdcapsule` | Distance from a thick segment, including a circle for coincident ends |
| `a b sdunion`, `a b sdintersect`, `a b sdcut` | Either shape, their intersection, or the first with the second removed |
| `d width sdstroke` | Outline centered on the boundary, full width in local units |
| `d pixelWidth sdcover` | Coverage from 0 to 1. Use local units per pixel. Nonpositive width includes the boundary in a hard mask |

Subtract the center from the query point for translation. Negative sizes clamp to zero. Negative distance means inside. Min/max combinations preserve the inside test but can lose exact distance near overlapping surfaces. For a ring with a usable interior, take the stroke before testing for contact.

## Work in linear light

Use `srgblinear` and `linearsrgb` for one normalized channel. `R G B rgblinear` decodes display bytes. `r g b rgbbytes` and `r g b rgbhex` encode linear channels with clipping and nearest-byte rounding. `r g b luminance` returns relative luminance. Supply linear primaries to `r g b r2 g2 b2 t rgbmix`. The weight clamps to 0…1. The result is opaque. Equal parts black and white yield `bcbcbc`. Decode palettes outside the pixel loop when rendering many pixels.

## Dither a limited palette

[Ordered dithering](core/std/dither.s) alternates neighboring palette colors to simulate intermediate shades. Apply it to display bytes after converting from linear light. Use screen coordinates for a stationary pattern or local coordinates to make the pattern move with a sprite.

```slang
std/core.s.
std/dither.s.

128 0 0 255 dither8 >            {255} //
128 1 0 255 dither8 >            {0} //
128 190 24 1 0 85 ditherrgb >    {85 170 0} //
```

| Word | Inputs | Result |
| --- | --- | --- |
| `bayer8` | x y | Rank from 0 through 63, repeated every eight pixels |
| `dither8` | value x y spacing | One quantized display byte |
| `ditherrgb` | red green blue x y spacing | Three display bytes sharing the same rank, so grays stay neutral |

Use integer coordinates and channels. Negative coordinates wrap. Channels clamp to 0 through 255. Spacing sets the distance between palette entries. Use 255 for two shades, 85 for four, 51 for six or 17 for sixteen. Any positive divisor of 255 works. Other integer spacings leave the clamped value unchanged.

The [freestanding filter](examples/dither.s) reads a positive width and spacing as decimal lines followed by raw grayscale bytes. It emits one byte per input pixel, including a partial final row. Run from the repository root with an installed compiler in `target/front`.

```sh
(cd core && ../target/front/slangc < ../examples/dither.s > ../target/front/dither) &&
    chmod +x target/front/dither
{ printf '256\n85\n'; cat gray.raw; } | target/front/dither > four-shades.raw
```

The input can contain up to 524,288 samples. Run `python3 tools/check_dither.py target/front/slangc` with the current CLI in `target/release/s3` to check the embedded library and the freestanding filter against an independently constructed Bayer matrix.

## Schedule a voice

```
std/music.s.
69 notehz >
3.5 120 48000 beatframe >
0.75 0.5 1 1 0.6 1 adsr >
```

This prints 440 Hz, frame 84000 and amplitude 0.375. The key was released halfway through attack. Release starts at the level reached at that instant. Computing each event from an absolute beat avoids accumulating rounded durations.

| Input and word | Result |
| --- | --- |
| `semitones pitchratio`, `note notehz`, `decibels dbgain` | Equal-tempered frequency ratio, frequency with A4 at 440 Hz, amplitude multiplier |
| `beats bpm beatseconds`, `beat bpm rate beatframe` | Time or nearest sample index. Nonpositive tempo or rate returns zero with clear `ow` |
| `pan pangains` | Left and right gains with constant sum of squares. −1 is left, 0 center, 1 right |
| `time gateDuration attack decay sustain release adsr` | Linear amplitude. Time starts at note-on. Use one unit for all durations. Negative durations clamp to zero, sustain to 0…1 |

Zero-length stages switch instantly. A time before note-on or at and beyond release end gives silence. Sum voices before converting to PCM. Leave headroom for overlapping transients. Beacon uses a simple triangle wave for an offline example. It has no band limiting.

## Encode a file in memory

`std/media.s.` consumes and returns hex byte strings. Check `ow` before saving. A malformed buffer, inconsistent dimensions or unsupported format returns `media-size-error` and clears `ow`.

| Input and word | Result |
| --- | --- |
| `width height pixels ppmbytes` | Binary P6 pixmap with exactly three RGB display bytes per pixel in top-to-bottom row order. Dimensions 1…65535 |
| `amplitude pcm16` | Saturated signed little-endian sample. −1 gives `0080`, 1 gives `ff7f` |
| `rate channels samples wavbytes` | PCM16 RIFF/WAVE with complete mono or interleaved left/right frames. Rate 1…768000 Hz |

Keep the complete encoded file within the 16 MiB byte limit. Hex occupies twice the byte count before temporary copies. Build rows or audio blocks separately, as in Beacon. Large renders need streaming sinks. The compiler roadmap tracks bounded numeric buffers for that work.
