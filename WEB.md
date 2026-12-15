# s on the GPU in the browser: plan

Single-map compute export and [full-screen fragment shaders](WGSL.md#pixel-shaders) work today. Echo Court draws a dynamic background directly to a WebGPU canvas. The general web command and automatic canvas lowering below remain design goals.

The browser runs an s program built for it: the program's own code as JavaScript, each fork that is a kernel (the same forks s3 native makes SIMD kernels of) as a WebGPU compute shader in WGSL, and the canvas on the GPU, shown each `px>` with no copy back to the CPU. No server process runs the program.

## 1. What is built

- **`s3 web file.s -o dir`** writes `dir/index.html`, `dir/prog.js` and the shaders inside prog.js. The page shows the canvas with the pictures tab's viewer (zoom, pan, readout, save) and runs the program at once.
- The input is the residue the partial evaluator already produces for s3 native and s3 bend: the same IR, a third writer.
  - `emit_js.rs`: IR to JavaScript, the host.
  - `emit_wgsl.rs`: kernel lane functions to WGSL.
- The editor's ▶ live menu gets **in the browser**: the server builds with `s3 web` and the pictures tab runs prog.js in the page; frames never cross the network.
- The site's live examples get a **run on the GPU** button using the same prog.js loader, built at site generation.

## 2. The host: emit_js.rs

- **Values** as in prelude.rs:
  - a number is a JS number (f64, so the same as the machine);
  - text is a JS string;
  - V is a number or a string;
  - a list of numbers is a Float64Array-backed list, other lists are arrays.
- **fmt** writes numbers as `rt::fmt_num` does.
- **Functions** are JS functions. Tail calls become loops, as in emit_rs.
- **The program is one async function.** `px>` and kernel readbacks are `await`s; everything else is plain code.
- **Words with no meaning in a page stop the build with a message:** files, the shell, threads, workers, tcp, stdin. `<_` reads from a text box when the page gives one.
- **Bar for correctness:** the corpus (30 programs) and the input programs of `core/tests/bend` built with `s3 web` and run in node print what the machine prints, by the existing ndiff and check scripts.

## 3. Kernels: emit_wgsl.rs

- **What becomes a shader.** A fork that s3 native makes a kernel: a lane function over numbers (`f{n}_v` in emit_rs), its captured numbers passed as a uniform, one output list per value the lane leaves.
- **Shape:** workgroups of 256, one invocation per item, items and outputs in storage buffers.
- **Numbers are f32 in WGSL** (it has no f64), as in Bend. A colour computed on the GPU may land one value apart from the machine's.
  - The page says so beside the picture.
  - A CPU path in the same prog.js, f64 in JS, gives the machine's bytes. It is used when WebGPU is missing, or when the page is asked for exact.
- **`%` in a lane is floor-based remainder in f32.** The exact rerun native does on a flagged lane is not possible on the GPU. The CPU path keeps it.

## 4. Lists and the canvas on the GPU

- A list a kernel writes stays in a GPU buffer and is read back (mapAsync, awaited) only when host code reads an item, its length or the whole list.
- An unchanged input list is uploaded once: a list version number, compared each dispatch.
- A list of indices 0..n-1 built by a loop the evaluator sees whole is not uploaded: the shader takes the index from its invocation id.
- **The canvas is an rgba8 storage texture.**
  - `px=` fed directly by kernel outputs is fused: the kernel writes the texture, and the lists are not kept unless the host reads them.
  - `px`, `px[]`, `px*` and baked blits from the host go to a CPU copy of the dirty rows, written to the texture with writeTexture before the next dispatch or present.
  - `@px` and `>px` read back, awaited.
- **`px>`** presents the texture with one full-screen draw (nearest filtering at the viewer's zoom). It then waits for the next of hz steps on requestAnimationFrame and sets `tick sec mx my mb key keys` from the page's events, as in the studio.
- **`>px`** in the page offers the PNG as a download, written by pix.rs's encoder ported to JS (already in s_fx.js).

## 4b. Lists, before the browser work

Measured at 1024², with the moving two-fork shader writing to the canvas:
- **Kernels.** The two SIMD kernels take about 1.5 ms each.
- **The rest of a frame, before.** The other ~19 ms of a 22 ms frame went to clearing two new 8 MB output columns, writing the canvas channel by channel with a branch per value, and copying each frame twice before sending it.
- **Done (this commit).**
  - Output columns are allocated uncleared, since the kernel writes every item.
  - `px=` writes all three channels in one branch-free pass.
  - Frames go out header first, then rows straight from the canvas.
  - Result: 13 ms a frame (58 fps uncapped, from 42); 512² from 177 to 249 fps. Through s3-studio's WebSocket, on this two-core machine, 56 fps at 60 Hz.
- **Done since, in s3 native:**
  - **Fusion:** a fork whose outputs only feed `px=` writes canvas bytes from its kernel. 1024²: 13 → 5.7 ms a frame (105 fps). 512²: 423 fps.
  - **Row bands over cores** for `px=`, `px*` and large `px[]`, in the machine and native alike. Full HD fused forks run at 14 ms a step on two cores.
  - **A list known whole** is made once where it is written: 1M reads at run-time indexes went from 87 to 40 ms.
  - **Index lists from the lane index measured no gain on the CPU** (kernel 3.0 ms with, 2.9 without; the kernel is bound by its canvas writes), so they are left out of s3 native and stay for WGSL, where they save an upload.
  - **A list of known length is already its items** in the evaluator (`AL::K`): a 3-item list carried through a million-step loop compiles to three f64 registers (19 ms, against the machine's 619).
  - **`@@` and `@=`** are in the machine, s3 build, s3 native, s3 bend and the page, with the same output from each.
  - **Columns reused across steps.** Each kernel site keeps the last few columns it wrote; one that nothing else holds any more (Arc count 1) is written again in place of a new allocation. At 1024² with the two forks not fused: page faults 13,223 → 7,985 over the run, frame 18.2 → 17.3 ms. The gain is small because the allocator already hands back freed memory once columns are not cleared; it is mostly the page faults of fresh 8 MB mappings that go. A site holds at most 3 columns between steps.
  - **Forks in a chain are one fork** (forkfuse.rs). A list read only by a later fork over it (and for its length, which is its input's) is never made: one lane runs both, in vectors, with the remainder check carried through the lanes it calls. Three forks over 4M numbers: 8.2–9.1 → 2.8–3.5 ms a round. A two-fork chain into `px=` at 1024²: 2.8 → 2.5 ms of kernel a step, the rest being canvas writes.
  - **Drain loops move their items at once** (drains.rs). A function that pops the last item of one list onto another until the first is empty becomes "the second, then the first reversed; the first empty", moving the items when nothing else holds the list. std/sh.s has four such loops.
  - **Line words over lines from input are built** (pe.rs, std/line.s). A depth over such a line compared with 0 says on which path the line is empty, so the drain loops of `gather`, `rev`, `map`, `filter`, `fold`, `count` and `sum` end with an empty line the build knows; std/line.s sets `_lv` to 0 when it loads, so a loop's rounds agree on it.
  - **The walks of std/line.s run at once** (drains.rs): drains with the missing-item fallback, the index walk of `spill` (`lspill`), pops with nowhere to go, and a drain pushing e(last item) becomes a fork of e over the list reversed. std/sh.s has 11 such loops.
  - **Words become numbers and numbers become text without an allocation per item** (`vof_str`, `fmt_to`; `join` writes one buffer). 300k numbers on one input line: read and split 54 → 21 ms; `rev` 132 → 45 ms, with the machine's output.
  - **A fork read only at a few items is not run** (forkfuse.rs, `picks`). A fork whose list is read by at most 8 item reads, with a lane of lets and one value, becomes the lane on those items of its input, with the missing-item text past the end. A chain of forks read at one item is one expression.
- **Next, in WGSL:**
  1. **Fusion.** A fork whose outputs only feed `px=` writes canvas bytes from the kernel. No f64 columns at all: 2 × 8 MB written and 3 × 8 MB read saved each frame at 1024².
  2. **Index lists from the lane index.** A list built as 0..n−1 by a loop the evaluator sees whole is not read; the kernel takes its index. 8 MB a fork saved at 1024².
  3. **Columns reused across steps,** as s3 native now does: a GPU buffer whose list nobody holds is the next dispatch's output buffer.
- **Small lists (smallvec).**
  - The picture lists are a million items, where inline storage changes nothing.
  - Inline storage pays only for programs that make and drop many lists of a few items. Native lists are `Arc<Vec<…>>`, so the Arc allocates anyway; the win needs a list type holding up to 8 items inline with copy-on-write beside it.
  - Native programs compile with rustc alone, so this is a type in the prelude, or smallvec's source carried in it.
  - Done only if the corpus and the input programs show allocation over a tenth of their time, measured first.

## 4c. Chunks and threads, and lists with no length

**Chunks over cores.**
- A kernel fork over 65,536 items or more already runs in chunks, one per core (`kr` in emit_rs). Full HD is 2,073,600 items, so its forks are already split.
- These parts still run on one thread:
  - `px=`;
  - baked blits and `px[]` over large areas;
  - the frame copy to the socket;
  - the fused kernel of §4b.
- Each becomes row bands, one per core, from a canvas of 65,536 pixels up (256² and larger). For the fused kernel, band k's lanes write band k's rows of the canvas, so the bands share nothing and need no locks.
- The dirty rows of a frame are the union of the bands that wrote.
- To be measured at 1920 × 1080 on 2, 4 and 8 cores, one thread against bands.

**A list of numbers whose length the build knows is its items, not a list.**
- When the evaluator knows a list's length (made by a known count, a fork over known lanes, or a known literal) and its items are numbers, s3 native writes it as one Rust array `[f64; N]` for N up to 64, or as N separate locals for N up to 8.
- There is no length field, no Arc and no heap. A reading index known at build time is a register; an unknown index is an array read with a bounds check.
- The SIMD lanes of a kernel step are the same thing: a block of 8 f64 is a `[f64; 8]` the compiler keeps in one AVX-512 register. A fork over a known 8 lanes is one register of work, not 8 calls.
- This is what smallvec would give, without the Arc: the list exists only as its items.

**Numbered names read as a list.**
- Names spelled with one prefix and a number, `p0 p1 p2 …`, are taken together as a list by a new word, `prefix @@`.
  - It puts `p0~ p1~ …` on the line, up to the first number with no value.
  - `prefix i n @@` puts the block of n starting at i.
  - The length is where the values stop. No count is kept, and no keys are read beyond the prefix and the numbers.
- `v… prefix @=` writes the values on the line to `p0 p1 …` in order.
- In s3 native, when the names and the count are known at build time, these are plain variables, registers when few: a block read is reading N variables and costs nothing more. When the count is unknown, the names live in one array per prefix, grown as numbers past its end are set, and the end is the first unset slot (a bitset beside the array).
- The machine keeps them as names, read in order.

## 5. Order of increments

Each increment ends runnable, with its tests, as a commit.

0. **§4b and §4c in s3 native and the machine**, measured as stated there, before any browser work: the WGSL kernels inherit fusion, index lists, bands and known-length lists from the same IR.
1. **emit_js.rs and the JS prelude.** The corpus and the input programs pass in node.
2. **The pixel words in the JS prelude, and `px>` on requestAnimationFrame.** examples/pixels.s and examples/live.s run in a page; the pictures are byte for byte the machine's.
3. **emit_wgsl.rs kernels with GPU-resident lists.** examples/shade.s on the GPU at 512² and 1024². The CPU path gives the machine's bytes, the GPU path is within one value.
4. **Fusion of kernel outputs into the canvas texture, and index lists from the invocation id.**
5. **`s3 web`, the editor's in-the-browser live mode, and the site's run on the GPU.**
6. **Measured and printed** for the moving shade at 512², 1024², 2048², each on the GPU path, the CPU path and s3 native over the WebSocket:
   - frame ms;
   - kernel ms (timestamp queries where the browser has them);
   - upload and readback bytes per frame.

## 6. Where it ends

- **Host code is JavaScript on one thread.** A program whose time goes into host loops, not forks, runs at JS speed, between the machine and s3 native.
- **Only kernel forks reach the GPU.** A fork whose lanes hold text, lists or effects runs on the CPU, one lane at a time.
- **f32 on the GPU,** as stated in §3.
- **WebGPU needs a browser that has it** (Chrome and Edge, Safari 26 and later, Firefox where enabled). Without it the CPU path runs.
