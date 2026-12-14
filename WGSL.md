# Numeric lanes on WebGPU

```sh
cargo build --locked --release -p s3-cli
target/release/s3 wgsl examples/echo-ripple.s -o target/ripple.wgsl
target/release/s3 run examples/echo-ripple.s 19
```

The first command after the build extracts a compute shader. The second runs the whole example on the CPU with a radius of 19. The shader exports the arithmetic of the lane. The caller supplies the input values and captures, and owns dispatch and presentation. The broader [web exporter](WEB.md) remains planned.

## Calling the shader

The [writer](core/src/bend/emit_wgsl.rs) consumes the same typed numeric records that [lower.s](core/src/bend/lower.s) prepares for LLVM. It runs after specialization, liveness and fusion. A source must leave exactly one eligible numeric map with one live numeric result. The compiler rejects extra maps, including incompatible alternatives, and unsupported lane effects. Ordinary host statements such as preparing the input list, printing a result or reading an argument stay outside the shader.

| Interface | Contract |
| --- | --- |
| `s3_lane(v0, a0, …)` | One f32 input, zero to four live numeric captures, one f32 result. A custom shader can call this directly. |
| Group 0, binding 0 | Read-write storage buffer of f32 values. Each invocation replaces its own element. The binding size determines the logical length. |
| Group 0, binding 1 | Omit when there are no captures. Otherwise bind 16 uniform bytes, a vec4 of f32 values in emitted parameter order, padding unused slots with zero. |
| `s3_map` | Dispatch `ceil(length / 256)` workgroups in X. Skip empty buffers. An explicit length check protects the tail. |

The capture order follows compiler output. It can change with optimization. A capture may already contain a computed value. There is no general argument-to-uniform adapter yet. In [the ripple](examples/echo-ripple.s), v0 is squared pixel distance and a0 is the radius. See [the dispatch test](studio/web/test/gpu.py) for buffer setup, execution and readback.

Arithmetic, ordered comparisons, boolean operations and selections use f32 and bool. The shared lowerer expands Euclidean remainder into a truncated remainder and correction. Literal conversion rejects nonfinite f32 results. Rounding, contraction, division by zero and exceptional floating-point results can differ from the CPU. Keep the CPU path for exact behavior, especially where a rounding difference changes a decision.

## Echo Court

[The game](ECHO.md#play-offline) embeds the emitted shader and compact CPU opacity tables at build time. The CPU evaluates 2,049 possible squared distances for each of 14 radii. Edit the lane in the example and rebuild to change the effect. Keep the radius capture, the table length and integer alpha range 0 through 255.

The [browser renderer](studio/web/court/ripple.js) calls the generated lane from an 8 by 8 compute entry point. Each invocation computes its own distance and writes one packed pixel. A single dispatch covers fourteen 65 by 65 frames. It reads back 236,600 bytes once, checks every alpha against the CPU and releases the device. Animation then draws a region of the cached image. The game uses its CPU tables if WebGPU is missing, initialization fails or any alpha disagrees. Append `#cpu` to the page address to force the reference path.

This workload tests the shader compiler and amortizes preparation across collisions. Adapter startup and readback may cost more than rendering this small effect on the CPU. Measure larger dynamic effects on physical devices before choosing a GPU performance threshold.

## Checks

```sh
cargo test --release --locked -p s3-cli --test wgsl --test llvm
python3 -B tools/check_ripple.py
npm ci --prefix studio/web
node studio/web/court/build.mjs
python3 -B studio/web/test/court.py
python3 -B studio/web/test/gpu.py
```

The CPU comparison needs a linker and clang or llvmlite. Browser checks use Playwright Chromium. The GPU check requests software Vulkan with SwiftShader. It verifies the atlas, dispatches both even and odd widths, exercises a 257-element wave with negative indices, and deliberately changes one shader expression in a temporary copy to check fallback. Hardware performance, runtime compilation of arbitrary projects and GPU-resident canvas output remain open.
