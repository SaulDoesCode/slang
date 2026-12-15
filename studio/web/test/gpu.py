"""Exercise generated compute kernels and the standalone game on software WebGPU."""
import os
from pathlib import Path
import subprocess
import tempfile
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[3]
CLI = ROOT / "target/release/s3"
OUT = ROOT / "target/court"
URL = (OUT / "echo-court.html").as_uri()
DISPATCH = """async ({code, values, captures}) => {
  const device = await (await navigator.gpu.requestAdapter()).requestDevice()
  try {
    const module = device.createShaderModule({code})
    const pipeline = await device.createComputePipelineAsync({
      layout: 'auto', compute: {module, entryPoint: 's3_map'}
    })
    const size = values.length * 4
    const input = device.createBuffer({size, usage: GPUBufferUsage.STORAGE |
      GPUBufferUsage.COPY_DST | GPUBufferUsage.COPY_SRC})
    const staging = device.createBuffer({size, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ})
    device.queue.writeBuffer(input, 0, new Float32Array(values))
    const entries = [{binding: 0, resource: {buffer: input}}]
    if (captures.length) {
      const params = device.createBuffer({size: 16, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST})
      device.queue.writeBuffer(params, 0, new Float32Array(captures))
      entries.push({binding: 1, resource: {buffer: params}})
    }
    const group = device.createBindGroup({layout: pipeline.getBindGroupLayout(0), entries})
    const encoder = device.createCommandEncoder()
    const pass = encoder.beginComputePass()
    pass.setPipeline(pipeline)
    pass.setBindGroup(0, group)
    pass.dispatchWorkgroups(Math.ceil(values.length / 256))
    pass.end()
    encoder.copyBufferToBuffer(input, 0, staging, 0, size)
    device.queue.submit([encoder.finish()])
    await staging.mapAsync(GPUMapMode.READ)
    return Array.from(new Float32Array(staging.getMappedRange()))
  } finally { device.destroy() }
}"""


def check(page, name, values, captures, expected):
    path = OUT / (name + ".wgsl")
    subprocess.run([CLI, "wgsl", ROOT / f"examples/{name}.s", "-o", path], check=True)
    result = page.evaluate(DISPATCH, dict(code=path.read_text(), values=values, captures=captures))
    if result != expected:
        raise SystemExit(f"Wrong GPU output for {name} with {len(values)} items")


with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=os.getenv("CHROMIUM"), args=[
        "--enable-unsafe-webgpu", "--use-angle=swiftshader", "--enable-features=Vulkan",
        "--use-vulkan=swiftshader"])
    page = browser.new_page()
    page.goto(URL + "#cpu")
    page.wait_for_function("document.querySelector('#renderer').textContent === 'CPU'")
    assert page.evaluate("document.querySelector('#field canvas').width") == 210
    page.goto("about:blank")
    page.add_init_script("""if (window.GPUAdapter) {
      const request = GPUAdapter.prototype.requestDevice
      GPUAdapter.prototype.requestDevice = async function (...args) {
        const device = await request.apply(this, args)
        window.courtDevice ??= device
        return device
      }
    }""")
    page.goto(URL)
    page.wait_for_function("document.querySelector('#renderer').textContent === 'WebGPU'")
    assert page.evaluate("document.querySelector('#field canvas').width") == 420
    frames = []
    for width, height, values in [(420, 320, [0, 165, 16, 0]), (419, 319, [255.5, 21, 196, 14]),
                                  (420, 320, [41, 219, 160, 7])]:
        rows = {}
        for y in [0, 77, 160, 196, height - 1]:
            row = subprocess.check_output([CLI, "run", ROOT / "examples/echo-current.s",
                                           str(y), *map(str, values)])
            rows[str(y)] = list(map(int, row.split()))
            assert len(rows[str(y)]) == 420
        frames.append(dict(width=width, height=height, values=values, rows=rows))
    test = Path(__file__).with_name("current.mjs").read_text()
    result = page.evaluate("""async ({test, ...inputs}) => {
        const module = await import('data:text/javascript,' + encodeURIComponent(test))
        return module.checkCurrent(inputs)
    }""", dict(test=test, code=(OUT / "echo-current.wgsl").read_text(),
                                      js=(OUT / "echo-current.mjs").read_text(), frames=frames))
    print("Fragment check", result)
    sprites = Path(__file__).with_name("sprites.mjs").read_text()
    print("Sprite replay", page.evaluate("""async source => {
        const module = await import('data:text/javascript,' + encodeURIComponent(source))
        return module.replaySprites()
    }""", sprites))
    page.click("#go")
    page.wait_for_function("document.querySelector('#status').textContent.startsWith('Tick')")
    page.evaluate("window.courtDevice.destroy()")
    page.wait_for_function("document.querySelector('#renderer').textContent === 'CPU'")
    page.keyboard.press("Space")
    assert page.text_content("#status") == "Paused"
    assert page.evaluate("!!document.querySelector('#field canvas').getContext('2d')")
    assert page.evaluate("""() => {
        const ctx = document.querySelector('#sprites canvas').getContext('2d')
        return ctx && ctx.getImageData(44, 400, 1, 1).data[3] > 240
    }""")
    for width in (64, 65):
        values = [(x - 32)**2 + (y - 32)**2 for y in range(width) for x in range(width)]
        check(page, "echo-ripple", values, [19], [max(0, 248 - 5 * abs(x - 361)) for x in values])
    # Include negative operands to exercise Euclidean remainder correction.
    values = list(range(-128, 129))
    expected = [(abs(i % 128 / 32 - 2) - 1) * min(i, 47999 - i, 256) / 512 for i in values]
    check(page, "triangle", values, [], expected)
    # Break only the GPU calculation in a disposable copy. The CPU data stays intact.
    with tempfile.TemporaryDirectory() as tmp:
        html = (OUT / "echo-court.html").read_text(encoding="utf8")
        bad = Path(tmp) / "mismatch.html"
        bad.write_text(html.replace("let opacity = s3_lane", "let opacity = 1.0 + s3_lane"), encoding="utf8")
        warnings = []
        page.on("console", lambda message: warnings.append(message.text))
        page.goto(bad.as_uri())
        page.wait_for_function("document.querySelector('#renderer').textContent === 'CPU'")
        assert any("Ripple alpha mismatch" in line for line in warnings), warnings
    browser.close()
    print("WebGPU atlas, CPU override, mismatch fallback, 64², 65² and 257-element dispatches passed")
