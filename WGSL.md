# Numeric lanes on WebGPU

```sh
cargo build --locked --release -p s3-cli
target/release/s3 wgsl examples/echo-ripple.s -o target/ripple.wgsl
target/release/s3 run examples/echo-ripple.s 19
```

The first command after the build extracts a compute shader. The second runs the whole example on the CPU with a radius of 19. The shader exports the arithmetic of the lane. The caller supplies the input values and captures, and owns dispatch and presentation. The broader [web exporter](WEB.md) remains planned.

## Compute shaders

The [writer](core/src/bend/emit_wgsl.rs) consumes the same typed numeric records that [lower.s](core/src/bend/lower.s) prepares for LLVM. It runs after specialization, liveness and fusion. A source must leave exactly one eligible numeric map with one live numeric result. The compiler rejects extra maps, including incompatible alternatives, and unsupported lane effects. Ordinary host statements such as preparing the input list, printing a result or reading an argument stay outside the shader.

| Interface | Contract |
| --- | --- |
| `s3_lane(v0, a0, …)` | One f32 input, zero to four live numeric captures, one f32 result. A custom shader can call this directly. |
| Group 0, binding 0 | Read-write storage buffer of f32 values. Each invocation replaces its own element. The binding size determines the logical length. |
| Group 0, binding 1 | Omit when there are no captures. Otherwise bind 16 uniform bytes, a vec4 of f32 values in emitted parameter order, padding unused slots with zero. |
| `s3_map` | Dispatch `ceil(length / 256)` workgroups in X. Skip empty buffers. An explicit length check protects the tail. |

The capture order follows compiler output. It can change with optimization. A capture may already contain a computed value. There is no general argument-to-uniform adapter yet. In [the ripple](examples/echo-ripple.s), v0 is squared pixel distance and a0 is the radius. See [the dispatch test](studio/web/test/gpu.py) for buffer setup, execution and readback.

Arithmetic, ordered comparisons, boolean operations and selections use f32 and bool. The shared lowerer expands Euclidean remainder into a truncated remainder and correction. Literal conversion rejects nonfinite f32 results. Rounding, contraction, division by zero and exceptional floating-point results can differ from the CPU. Keep the CPU path for exact behavior, especially where a rounding difference changes a decision.

## Pixel shaders

```sh
target/release/s3 wgsl --fragment examples/echo-current.s -o target/field.wgsl --cpu target/field.mjs
target/release/s3 run examples/echo-current.s 160 41 219 160 7
```

The first command generates a complete single-pass shader and an optional JavaScript fallback. The second prints the 420 colors of row 160 for one frame. The Slang source builds a list of column indices for the CPU reference. The shader gets those indices from the rasterizer.

| Interface | Contract |
| --- | --- |
| `s3_vertex` | Draw three vertices with the default triangle list topology. No vertex buffer is needed. |
| `s3_fragment` | The lane input is the integer pixel column. Its first live capture, if present, is the integer row. Origin is top left. |
| Group 0, binding 0 | For additional captures, supply one 16-byte uniform buffer. Up to four f32 values in emitted order, padded with zeros. Omit the binding when only coordinates are used. |
| Color | Return `red × 65536 + green × 256 + blue` with integer channels from 0 to 255. Finite values clamp to the RGB24 range and truncate. Output alpha is 1. Use an unorm target for direct byte values. |
| `s3Pixel(x, y, params)` | Named ES module export returning the packed integer for the same pixel coordinates and uniform values. |

The first live capture becomes the row even if its source variable has a different name. Check the emitted arguments after editing. [Echo Current](examples/echo-current.s) uses the four remaining slots for phase, ball X, ball Y and impact strength. To change the contours, edit `paint$` and run `node studio/web/court/build.mjs`. The two tints are packed RGB increments per brightness level. Keep each channel below 256 to avoid carrying into its neighbor.

The CPU writer emits straight-line JavaScript from the same numeric records and rounds individual operations with `Math.fround`. This is an f32 fallback. Slang itself uses f64. Avoid exceptional values and test edge pixels on each target.

## Echo Court

The [field renderer](studio/web/court/current.js) binds a single reusable uniform buffer and renders the changing 420 × 320 surface directly into a WebGPU canvas. Each update writes 16 bytes. No field pixels return to the host during play. The 1050 × 800 foreground retains full resolution. The CPU path samples alternate rows and columns at up to 30 updates per second. Game logic stays at 60 Hz. The browser switches to CPU rendering on device loss.

[The game](ECHO.md#play-offline) also embeds a compute shader and compact CPU opacity tables for the collision ripples. The CPU evaluates 2,049 possible squared distances for each of 14 radii. The [atlas builder](studio/web/court/ripple.js) dispatches once, reads 236,600 bytes, compares every alpha and releases the temporary buffers. Animation draws the cached image. A mismatch selects the CPU path. Append `#cpu` to the page address to force it.

### Local measurements

The [render test](studio/web/test/current.mjs) compares every RGB channel and alpha across two 420 × 320 frames and one 419 × 319 frame. It also checks five rows per frame against the interpreter. Readback is confined to correctness checks. In one Chromium SwiftShader run, pipeline creation took 7.8 ms. Two batches of 30 changing frames without readback averaged 1.98 and 2.39 ms per frame through queue completion. The CPU sampling loop took 18.9 ms at full field resolution and 5.6 ms at half width and height, using the middle sample after four warmups and 20 measured passes. The CPU timing excludes canvas upload. These are software rendering measurements. Measure real GPU hardware and complete frame times separately.

## Checks

```sh
cargo test --release --locked -p s3-cli --test wgsl --test llvm
node tools/check_pixels.mjs
python3 -B tools/check_ripple.py
npm ci --prefix studio/web
node studio/web/court/build.mjs
python3 -B studio/web/test/court.py
python3 -B studio/web/test/gpu.py
```

The CPU comparison needs a linker and clang or llvmlite. Browser checks use Playwright Chromium. The GPU check requests software Vulkan with SwiftShader. It verifies the atlas, dispatches both even and odd widths, exercises a 257-element wave with negative indices, and deliberately changes one shader expression in a temporary copy to check fallback. It also exercises device loss during play. Hardware performance and the general web exporter remain open.
