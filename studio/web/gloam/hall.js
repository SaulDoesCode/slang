import { refreshTiles } from './finishes.js'
import { anchor } from './traversal.js'
import { faces, skins, texture, index } from './pieces.js'
import { software } from './software.js'
import { box, moduleMesh, swungRope, balcony, brazier, choirBell, watchman } from './models.js'
import { altitude, loftLight } from './levels.js'
import { glRenderer } from './webgl.js'
import shader from './hall.wgsl'
import { height, masonry, tile, plan } from './world.js'

const floats = 9
const up = [0, 0, 1]
const down = [0, 0, -1]
const ceiling = 5.3

// Pixel coordinates keep the small sprite artwork crisp without mip bleeding.
export const textureSheet = ( { tiles, sprites, flames }) => {
  const regions = {}
  const sheet = document.createElement('canvas')
  sheet.width = 512
  sheet.height = 768
  const pen = sheet.getContext('2d')
  const add = (name, source) => {
    const index = Object.keys(regions).length
    const x = index % 8 * 64
    const y = Math.floor(index / 8) * 128
    if (source instanceof ImageData) pen.putImageData(source, x, y)
    else pen.drawImage(source, x, y)
    regions[name] = [x + .5, y + .5, x + source.width - .5, y + source.height - .5]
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
  for (const [key, color] of Object.entries({
    brass: '#b0884b', wood: '#463023', cloth: '#702841', iron: '#667382', ember: '#ffd78a'
  })) {
    const c = document.createElement('canvas')
    c.width = 64
    c.height = 64
    const ctx = c.getContext('2d')
    ctx.fillStyle = color
    ctx.fillRect(0, 0, 64, 64)
    for (let i = 0; i < 64; i++) {
      ctx.fillStyle = 'rgba(0,0,0,' + (.08 + .075 * Math.sin(i * 17)) + ')'
      ctx.fillRect(i, 0, 1, 64)
    }
    add(key, c)
  }
  for (const name of skins) add(name, texture(name))
  return { pixels: pen.getImageData(0, 0, 512, 768).data, regions }
}

export const room = (s, quad) => {
  for (let y = 1; y < plan.length - 1; y++) {
    for (let x = 1; x < plan[y].length - 1; x++) {
      if (masonry(s, x, y)) continue
      const z = height(y)
      const slab = (h, name, normal) => quad(name, [x, y, h], [x + 1, y, h],
        [x + 1, y + 1, h], [x, y + 1, h], normal)
      slab(z, s.paint[index(x, y)] || { c: 'rug', s: 'floor', m: 'metal' }[s.floor[y][x]], up)
      slab(ceiling, 'floor', down)
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const a = x + dx
        const b = y + dy
        const wall = masonry(s, a, b)
        const top = wall ? ceiling : height(b)
        if (top <= z) continue
        const k = wall ? tile(s, a, b) : 'metal'
        const name = k === '#' ? s.paint[index(a, b)] || ((a + b) % 3 === 0 ? 'banner' : k) : k
        const x0 = x + (dx === 1 ? 1 : 0)
        const y0 = y + (dy === 1 ? 1 : 0)
        const x1 = x0 + Math.abs(dy)
        const y1 = y0 + Math.abs(dx)
        if (wall) {
          const upper = (a * 3 + b) % 4 === 0 ? 'W' : '#'
          quad(upper, [x0, y0, top], [x1, y1, top], [x1, y1, 2.65], [x0, y0, 2.65],
            [-dx, -dy, 0], upper === 'W' ? .62 : 0)
        }
        const edge = wall ? 2.65 : top
        quad(name, [x0, y0, edge], [x1, y1, edge], [x1, y1, z], [x0, y0, z],
          [-dx, -dy, 0], k === 'W' ? .85 : 'DX'.includes(k) ? .38 : 0)
      }
    }
  }
  structures(s, quad)
  // Vault ribs above the nave. Eight sloped facets per crossing.
  for (const x of [6.5, 9.5, 12.5, 15.5]) {
    for (let i = 0; i < 8; i++) {
      const y = 7 + i / 8
      const curve = t => 4.14 + .94 * Math.sin(Math.PI * t / 8)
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

const gpuRenderer = async (canvas, pixels, indices, size, lost) => {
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
  const atlas = device.createTexture({ size: [512, 768], format: 'rgba8unorm',
    usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST })
  device.queue.writeTexture({ texture: atlas }, pixels, { bytesPerRow: 2048 }, [512, 768])
  const sampler = device.createSampler({ magFilter: 'linear', minFilter: 'linear' })
  const buffer = (size, usage) => device.createBuffer({ size, usage: usage | GPUBufferUsage.COPY_DST })
  const camera = buffer(48, GPUBufferUsage.UNIFORM)
  const fire = buffer(152 * 120 * 4, GPUBufferUsage.STORAGE)
  const group = device.createBindGroup({ layout: pipeline.getBindGroupLayout(0), entries: [
    { binding: 0, resource: { buffer: camera } }, { binding: 1, resource: atlas.createView() },
    { binding: 2, resource: { buffer: fire } }, { binding: 3, resource: sampler }
  ] })
  const vertices = buffer(size, GPUBufferUsage.VERTEX)
  const index = buffer(indices.byteLength, GPUBufferUsage.INDEX)
  device.queue.writeBuffer(index, 0, indices)
  return (data, fixed, offset, params, lights, repaint) => {
    if (repaint) device.queue.writeTexture({ texture: atlas }, pixels, { bytesPerRow: 2048 }, [512, 768])
    device.queue.writeBuffer(camera, 0, params)
    if (lights) device.queue.writeBuffer(fire, 0, lights)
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
    pass.setIndexBuffer(index, 'uint32')
    pass.drawIndexed(offset / (4 * floats) * 6)
    pass.end()
    device.queue.submit([encoder.finish()])
  }
}

export const hall = async (canvas, art, lost, cpu = false) => {
  const { pixels, regions } = textureSheet(art)
  const max = 32768
  const data = new Float32Array(max * 4 * floats)
  const indices = new Uint32Array(max * 6)
  for (let i = 0; i < max; i++) {
    const j = i * 4
    indices.set([j, j + 1, j + 2, j, j + 2, j + 3], 6 * i)
  }
  const gpu = cpu || location.hash === '#gl' ? null : await gpuRenderer(canvas, pixels, indices, data.byteLength, lost)
  const gl = !gpu && !cpu && glRenderer(canvas, pixels, indices, data.byteLength, lost)
  const submit = gpu || gl || software(canvas, pixels)
  canvas.dataset.backend = gpu ? 'WebGPU' : gl ? 'WebGL2' : 'CPU'
  let offset = 0
  let fixed = 0
  let previous, version, door, rope, bell, lamps
  let palette = '{}'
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
  return (s, time, lights, dirty, eye, flicker, lampKey) => {
    const active = s.climb && s.pieces[s.climb.id].kind === 'rope' ? s.climb.id : null
    const upload = previous !== s || s.revision !== version || s.open !== door ||
      active !== rope || s.bell !== bell || lampKey !== lamps
    let repaint = false
    if (upload) {
      const next = JSON.stringify(s.finishes)
      if (next !== palette) {
        refreshTiles({ pixels, regions }, s.finishes)
        palette = next
        repaint = true
      }
      offset = 0
      room(s, quad)
      // Only billboards, moving ropes and articulated guards change every frame.
      for (const o of s.objects) {
        if (o.kind === 'L') brazier(quad, o, altitude(o))
        if (o.kind === 'B' && !o.taken) choirBell(quad, o, altitude(o))
      }
      rope = active
      lamps = lampKey
      bell = s.bell
      fixed = offset

      previous = s
      version = s.revision
      door = s.open
    }

    const { x, y, facing, pitch } = s.p
    const u = Math.cos(facing)
    const v = Math.sin(facing)
    const params = new Float32Array([x, y, eye + altitude(s.p) + s.jump, s.lamp ? 3 : 0,
      u, v, Math.cos(pitch), Math.sin(pitch), flicker, 0, 0, 0])
    offset = fixed
    if (active !== null) swungRope(quad, anchor(s, active), s.climb)
    const actor = o => {
      if (o.taken || o.kind === 'D' || o.kind === 'X') return
      const h = o.kind ? 1.24 : 1.63
      const base = altitude(o)
      const face = (name, z, width, size, glow, bias = 0) => {
        const l = o.x + v * width / 2 - bias * u
        const r = o.x - v * width / 2 - bias * u
        const a = o.y - u * width / 2 - bias * v
        const b = o.y + u * width / 2 - bias * v
        quad(name, [l, a, z + size], [r, b, z + size], [r, b, z], [l, a, z], [-u, -v, 0], glow)
      }
      if (!o.kind) watchman(quad, o, base)
      else if (o.kind !== 'L' && o.kind !== 'B') face(o.kind, base, h * .6, h, .54)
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
    submit(data, upload ? 0 : fixed, offset, params, dirty ? lights : null, repaint)
  }
}

export const structures = (s, quad, groundOnly = false, tag) => {
  if (!groundOnly) balcony(quad)
  for (const [id, loft] of Object.entries(groundOnly ? {} : s.lofts)) {
    tag?.(+id, true)
    const x = id % 19
    const y = Math.floor(id / 19)
    const z = loft.level / 100
    const glow = loftLight(s, x, y) * .035
    box(quad, 'wood', x, y, z - .16, 1, 1, .14, .065)
    box(quad, loft.skin, x, y, z - .02, 1, 1, .02, glow)
    for (const [dx, dy] of faces) {
      if (s.lofts[index(x + dx, y + dy)]?.level === loft.level) continue
      box(quad, 'brass', x + (dx === 1 ? .97 : 0), y + (dy === 1 ? .97 : 0),
        z, dx ? .03 : 1, dy ? .03 : 1, .012, .26 + glow)
    }
    if (loft.lamp) {
      box(quad, 'iron', x + .485, y + .485, 4.97, .03, .03, .33)
      box(quad, 'brass', x + .32, y + .32, 4.93, .36, .36, .05, .42)
      box(quad, 'ember', x + .38, y + .38, 4.74, .24, .24, .2, 1.3)
      box(quad, 'brass', x + .35, y + .35, 4.7, .3, .3, .04, .55)
    }
  }
  for (const [id, part] of Object.entries(s.pieces)) {
    const y = Math.floor(id / 19)
    tag?.(+id, false)
    moduleMesh(quad, part, id % 19, y, height(y), ...faces[part.face], groundOnly || +id !== s.climb?.id)
  }
  for (const [key, kind] of Object.entries(s.walls)) {
    if (kind !== 'shelf') continue
    tag?.(+key, false)
    const x = Number(key) % 19
    const y = Math.floor(Number(key) / 19)
    box(quad, s.paint[key] || 'wood', x - .012, y - .012, height(y), 1.024, 1.024, 2.58)
    for (let i = 0; i < 6; i++) {
      box(quad, 'brass', x - .024, y - .024, height(y) + .1 + i * .41, 1.048, 1.048, .035, .18)
    }
  }
}
