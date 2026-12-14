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
    page.goto("about:blank")
    page.goto(URL)
    page.wait_for_function("document.querySelector('#renderer').textContent === 'WebGPU'")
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
