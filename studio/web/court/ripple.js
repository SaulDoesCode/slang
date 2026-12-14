// Generate every animation phase in one dispatch. The game reuses the atlas.
const side = 65
const phases = 14
const pixels = side * side * phases
const shader = RIPPLE_SHADER + `
@group(0) @binding(2) var<storage, read_write> atlas: array<u32>;

@compute @workgroup_size(8, 8)
fn rings(@builtin(global_invocation_id) id: vec3<u32>) {
  if (id.x >= 65u || id.y >= 65u) { return; }
  let p = vec2<f32>(id.xy) - vec2<f32>(32.0);
  let opacity = s3_lane(dot(p, p), f32(id.z * 2u + 3u));
  let index = id.z * 4225u + id.y * 65u + id.x;
  atlas[index] = 0x006c96ffu | (u32(clamp(opacity, 0.0, 255.0)) << 24u);
}
`

// The embedded tables come from the s machine at build time.
const rows = RIPPLE_TABLES
const opacity = i => {
  const x = i % side - 32
  const y = Math.floor(i / side) % side - 32
  const [offset, values] = rows[Math.floor(i / (side * side))]
  return values[x * x + y * y - offset] ?? 0
}

const canvasFor = bytes => {
  const surface = document.createElement('canvas')
  surface.width = side
  surface.height = side * phases
  surface.getContext('2d').putImageData(new ImageData(bytes, side), 0, 0)
  return surface
}

const cpuAtlas = () => {
  const bytes = new Uint8ClampedArray(pixels * 4)
  for (let i = 0; i < pixels; i++) {
    bytes[i * 4] = 255
    bytes[i * 4 + 1] = 150
    bytes[i * 4 + 2] = 108
    bytes[i * 4 + 3] = opacity(i)
  }
  return canvasFor(bytes)
}

const gpuAtlas = async device => {
  const size = pixels * 4
  const module = device.createShaderModule({ code: shader })
  const pipeline = await device.createComputePipelineAsync({
    layout: 'auto', compute: { module, entryPoint: 'rings' }
  })
  const output = device.createBuffer({ size, usage: GPUBufferUsage.STORAGE | GPUBufferUsage.COPY_SRC })
  const read = device.createBuffer({ size, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ })
  try {
    const group = device.createBindGroup({
      layout: pipeline.getBindGroupLayout(0),
      entries: [{ binding: 2, resource: { buffer: output } }]
    })
    const encoder = device.createCommandEncoder()
    const pass = encoder.beginComputePass()
    pass.setPipeline(pipeline)
    pass.setBindGroup(0, group)
    pass.dispatchWorkgroups(Math.ceil(side / 8), Math.ceil(side / 8), phases)
    pass.end()
    encoder.copyBufferToBuffer(output, 0, read, 0, size)
    device.queue.submit([encoder.finish()])
    await read.mapAsync(GPUMapMode.READ)
    const bytes = new Uint8ClampedArray(read.getMappedRange())
    for (let i = 0; i < pixels; i++) {
      if (bytes[i * 4 + 3] !== opacity(i)) throw new Error('Ripple alpha mismatch at ' + i)
    }
    return canvasFor(bytes)
  } finally {
    read.destroy()
    output.destroy()
  }
}

export const ripples = label => {
  let surface
  const exact = () => {
    surface = cpuAtlas()
    label.textContent = 'CPU'
  }
  const prepare = async () => {
    if (!navigator.gpu || location.hash === '#cpu') return exact()
    const adapter = await navigator.gpu.requestAdapter()
    if (!adapter) return exact()
    const device = await adapter.requestDevice()
    try {
      surface = await gpuAtlas(device)
      label.textContent = 'WebGPU'
    } finally {
      // The copied atlas survives device loss. No GPU resources stay live.
      device.destroy()
    }
  }
  prepare().catch(error => {
    console.warn('Using CPU ripples', error)
    exact()
  })
  return (ctx, cx, cy, age) => {
    if (!surface) exact()
    const index = Math.min(phases - 1, Math.floor(age * phases))
    ctx.save()
    ctx.globalAlpha = 1 - age
    ctx.drawImage(surface, 0, index * side, side, side, cx - 144, cy - 144, 288, 288)
    ctx.restore()
  }
}
