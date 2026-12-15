import shader from './hall.wgsl'
import { height, solid, tile, plan } from './world.js'

const floats = 9
const up = [0, 0, 1]
const down = [0, 0, -1]
const ceiling = 2.55

// Pixel coordinates keep the small sprite artwork crisp without mip bleeding.
const textureSheet = (device, { tiles, sprites, flames }) => {
  const regions = {}
  const sheet = document.createElement('canvas')
  sheet.width = 512
  sheet.height = 640
  const pen = sheet.getContext('2d')
  const add = (name, source) => {
    const index = Object.keys(regions).length
    const x = index % 8 * 64
    const y = Math.floor(index / 8) * 128
    if (source instanceof ImageData) pen.putImageData(source, x, y)
    else pen.drawImage(source, x, y)
    regions[name] = [x + .01, y + .01, x + source.width - .01, y + source.height - .01]
  }
  for (const [name, bytes] of Object.entries(tiles)) add(name, new ImageData(bytes, 64))
  for (const [name, canvas] of Object.entries(sprites)) add(name, canvas)
  flames.forEach((frame, i) => add('fire' + i, frame))
  for (const mark of ['!', '?']) {
    const icon = document.createElement('canvas')
    icon.width = icon.height = 24
    const ctx = icon.getContext('2d')
    ctx.fillStyle = mark === '!' ? '#ff4632' : '#ffcf66'
    ctx.font = 'bold 23px monospace'
    ctx.fillText(mark, 5, 21)
    add(mark, icon)
  }
  const atlas = device.createTexture({ size: [512, 640], format: 'rgba8unorm',
    usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST })
  device.queue.writeTexture({ texture: atlas }, pen.getImageData(0, 0, 512, 640).data,
    { bytesPerRow: 2048 }, [512, 640])
  return { atlas, regions }
}

export const room = (s, quad) => {
  for (let y = 1; y < plan.length - 1; y++) {
    for (let x = 1; x < plan[y].length - 1; x++) {
      if (solid(s, x, y)) continue
      const z = height(y)
      const slab = (h, name, normal) => quad(name, [x, y, h], [x + 1, y, h],
        [x + 1, y + 1, h], [x, y + 1, h], normal)
      slab(z, { c: 'rug', s: 'floor', m: 'metal' }[s.floor[y][x]], up)
      slab(ceiling, 'floor', down)
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const a = x + dx
        const b = y + dy
        const wall = solid(s, a, b)
        const top = wall ? ceiling : height(b)
        if (top <= z) continue
        const k = wall ? tile(s, a, b) : 'metal'
        const name = k === '#' && (a + b) % 3 === 0 ? 'banner' : k
        const x0 = x + (dx === 1 ? 1 : 0)
        const y0 = y + (dy === 1 ? 1 : 0)
        const x1 = x0 + Math.abs(dy)
        const y1 = y0 + Math.abs(dx)
        quad(name, [x0, y0, top], [x1, y1, top], [x1, y1, z], [x0, y0, z],
          [-dx, -dy, 0], k === 'W' ? .85 : 'DX'.includes(k) ? .38 : 0)
      }
    }
  }
  // Vault ribs above the nave. Eight sloped facets per crossing.
  for (const x of [6.5, 9.5, 12.5, 15.5]) {
    for (let i = 0; i < 8; i++) {
      const y = 7 + i / 8
      const curve = t => 2.04 + .39 * Math.sin(Math.PI * t / 8)
      const a = curve(i)
      const b = curve(i + 1)
      quad('floor', [x, y, a], [x, y + .125, b], [x + .2, y + .125, b], [x + .2, y, a], down)
      for (const side of [0, .2]) {
        const u = x + side
        quad('#', [u, y, ceiling], [u, y + .125, ceiling], [u, y + .125, b],
          [u, y, a], [side ? 1 : -1, 0, 0])
      }
    }
  }
}

export const hall = async (canvas, art, lost) => {
  const adapter = await navigator.gpu?.requestAdapter()
  if (!adapter) return null
  const device = await adapter.requestDevice()
  device.lost.then(lost)
  device.onuncapturederror = e => lost(e.error)
  const context = canvas.getContext('webgpu')
  const format = navigator.gpu.getPreferredCanvasFormat()
  context.configure({ device, format })
  const module = device.createShaderModule({ code: shader })
  const pipeline = await device.createRenderPipelineAsync({
    layout: 'auto',
    vertex: { module, entryPoint: 'project', buffers: [{ arrayStride: floats * 4, attributes: [
      { shaderLocation: 0, offset: 0, format: 'float32x3' },
      { shaderLocation: 1, offset: 12, format: 'float32x2' },
      { shaderLocation: 2, offset: 20, format: 'float32x3' },
      { shaderLocation: 3, offset: 32, format: 'float32' }
    ] }] },
    fragment: { module, entryPoint: 'illuminate', targets: [{ format }] },
    depthStencil: { format: 'depth24plus', depthWriteEnabled: true, depthCompare: 'less' }
  })
  const depth = device.createTexture({ size: [canvas.width, canvas.height], format: 'depth24plus',
    usage: GPUTextureUsage.RENDER_ATTACHMENT }).createView()
  const { atlas, regions } = textureSheet(device, art)
  const buffer = (size, usage) => device.createBuffer({ size, usage: usage | GPUBufferUsage.COPY_DST })
  const camera = buffer(48, GPUBufferUsage.UNIFORM)
  const fire = buffer(152 * 120 * 4, GPUBufferUsage.STORAGE)
  const group = device.createBindGroup({ layout: pipeline.getBindGroupLayout(0), entries: [
    { binding: 0, resource: { buffer: camera } }, { binding: 1, resource: atlas.createView() },
    { binding: 2, resource: { buffer: fire } }
  ] })
  // At most six faces per tile plus ribs, two billboards per object and guards.
  const max = 2560
  const data = new Float32Array(max * 4 * floats)
  const vertices = buffer(data.byteLength, GPUBufferUsage.VERTEX)
  const indices = new Uint16Array(max * 6)
  for (let i = 0; i < max; i++) {
    const j = i * 4
    indices.set([j, j + 1, j + 2, j, j + 2, j + 3], 6 * i)
  }
  const index = buffer(indices.byteLength, GPUBufferUsage.INDEX)
  device.queue.writeBuffer(index, 0, indices)
  let offset = 0
  let fixed = 0
  let previous, version, door
  const quad = (name, a, b, c, d, n, glow = 0) => {
    const [l, t, r, bottom] = regions[name]
    const vertex = (p, u, v) => {
      data.set(p, offset)
      data[offset + 3] = u
      data[offset + 4] = v
      data.set(n, offset + 5)
      data[offset + 8] = glow
      offset += floats
    }
    vertex(a, l, t)
    vertex(b, r, t)
    vertex(c, r, bottom)
    vertex(d, l, bottom)
  }
  return (s, time, lights, dirty, eye, flicker) => {
    if (previous !== s || s.revision !== version || s.open !== door) {
      offset = 0
      room(s, quad)
      fixed = offset
      device.queue.writeBuffer(vertices, 0, data, 0, fixed)
      previous = s
      version = s.revision
      door = s.open
    }
    if (dirty) device.queue.writeBuffer(fire, 0, lights)
    const { x, y, facing, pitch } = s.p
    const u = Math.cos(facing)
    const v = Math.sin(facing)
    device.queue.writeBuffer(camera, 0, new Float32Array([x, y, eye + height(y) + s.jump, s.lamp ? 3 : 0,
      u, v, Math.cos(pitch), Math.sin(pitch), flicker, 0, 0, 0]))
    offset = fixed
    const actor = o => {
      if (o.taken || o.kind === 'D' || o.kind === 'X') return
      const h = o.kind ? 1.24 : 1.63
      const base = height(o.y)
      const face = (name, z, width, size, glow, bias = 0) => {
        const l = o.x + v * width / 2 - bias * u
        const r = o.x - v * width / 2 - bias * u
        const a = o.y - u * width / 2 - bias * v
        const b = o.y + u * width / 2 - bias * v
        quad(name, [l, a, z + size], [r, b, z + size], [r, b, z], [l, a, z], [-u, -v, 0], glow)
      }
      const away = !o.kind && (x - o.x) * Math.cos(o.facing) + (y - o.y) * Math.sin(o.facing) < 0
      face(o.kind || (away ? 'back' : 'guard'), base, h * .6, h, o.kind === 'L' ? .18 : .54)
      if (o.lit) {
        const size = h * (o.low ? .2 : .4)
        face('fire' + ((Math.floor(time / 85) + Math.floor(o.x + o.y)) % 16),
          base + h * .55, size, size, .93, .01)
      }
      if (o.target) face(o.alert ? '!' : '?', base + h, .25, .25, 1)
    }
    s.objects.forEach(actor)
    s.guards.forEach(actor)
    if (s.mark && s.mark.until > s.tick) actor({ ...s.mark, kind: 'coin' })
    device.queue.writeBuffer(vertices, fixed * 4, data, fixed, offset - fixed)
    const encoder = device.createCommandEncoder()
    const pass = encoder.beginRenderPass({
      colorAttachments: [{ view: context.getCurrentTexture().createView(), loadOp: 'clear',
        clearValue: [0.04, .05, .1, 1], storeOp: 'store' }],
      depthStencilAttachment: { view: depth, depthLoadOp: 'clear', depthClearValue: 1, depthStoreOp: 'discard' }
    })
    pass.setPipeline(pipeline)
    pass.setBindGroup(0, group)
    pass.setVertexBuffer(0, vertices)
    pass.setIndexBuffer(index, 'uint16')
    pass.drawIndexed(offset / (4 * floats) * 6)
    pass.end()
    device.queue.submit([encoder.finish()])
  }
}
