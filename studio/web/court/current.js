// Two independent surfaces. The court stays sharp while its field runs at 2/5 scale.
import { s3Pixel } from '../../../target/court/echo-current.mjs'
import { gpuAtlas } from './ripple.js'

const surface = (stride = 1) => {
  const canvas = document.createElement('canvas')
  canvas.width = 420 / stride
  canvas.height = 320 / stride
  canvas.setAttribute('aria-hidden', 'true')
  return canvas
}

const software = canvas => {
  const { width, height } = canvas
  const ctx = canvas.getContext('2d', { alpha: false })
  const image = ctx.createImageData(width, height)
  const data = image.data
  return params => {
    let i = 0
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) {
        const rgb = s3Pixel(2 * x, 2 * y, params)
        data[i++] = rgb >>> 16
        data[i++] = (rgb >>> 8) & 255
        data[i++] = rgb & 255
        data[i++] = 255
      }
    }
    ctx.putImageData(image, 0, 0)
  }
}

const hardware = async (device, canvas) => {
  const ctx = canvas.getContext('webgpu')
  const format = navigator.gpu.getPreferredCanvasFormat()
  ctx.configure({ device, format, alphaMode: 'opaque' })
  const module = device.createShaderModule({ code: CURRENT_SHADER })
  const pipeline = await device.createRenderPipelineAsync({
    layout: 'auto',
    vertex: { module, entryPoint: 's3_vertex' },
    fragment: { module, entryPoint: 's3_fragment', targets: [{ format }] }
  })
  const buffer = device.createBuffer({ size: 16, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST })
  const group = device.createBindGroup({
    layout: pipeline.getBindGroupLayout(0),
    entries: [{ binding: 0, resource: { buffer } }]
  })
  return params => {
    device.queue.writeBuffer(buffer, 0, params)
    const encoder = device.createCommandEncoder()
    const pass = encoder.beginRenderPass({
      colorAttachments: [{
        view: ctx.getCurrentTexture().createView(),
        loadOp: 'clear', clearValue: [0, 0, 0, 1], storeOp: 'store'
      }]
    })
    pass.setPipeline(pipeline)
    pass.setBindGroup(0, group)
    pass.draw(3)
    pass.end()
    device.queue.submit([encoder.finish()])
  }
}

export const current = (layer, label, ripple, sprites) => {
  const params = new Float32Array(4)
  const cpuCanvas = surface(2)
  const cpu = software(cpuCanvas)
  let render = cpu
  let last = -1
  let active
  layer.replaceChildren(cpuCanvas)
  const fallback = error => {
    if (error) console.warn('Using CPU field', error)
    sprites.restore()
    active?.destroy()
    active = null
    render = cpu
    if (!layer.hidden && layer.firstChild !== cpuCanvas) cpu(params)
    layer.replaceChildren(cpuCanvas)
    label.textContent = 'CPU'
  }
  const prepare = async () => {
    const adapter = await navigator.gpu?.requestAdapter()
    if (!adapter) return fallback()
    const device = await adapter.requestDevice()
    active = device
    const canvas = surface()
    const [gpu, atlas, show] = await Promise.all([
      hardware(device, canvas), gpuAtlas(device), sprites.prepare(device)
    ])
    show(fallback)
    ripple.use(atlas)
    render = gpu
    if (!layer.hidden) gpu(params)
    layer.replaceChildren(canvas)
    label.textContent = 'WebGPU'
    device.lost.then(() => { if (active === device) fallback() })
    device.addEventListener('uncapturederror', e => {
      if (active === device) fallback(e.error)
    })
  }
  if (location.hash === '#cpu') label.textContent = 'CPU'
  else prepare().catch(fallback)
  return (tick, x, y, strength) => {
    if (layer.hidden) { last = -1; return }
    if (tick === last || (render === cpu && tick === last + 1 && last >= 0)) return
    last = tick
    params[0] = tick % 512 / 2
    params[1] = 21 + 18 * x
    params[2] = 16 + 18 * y
    params[3] = strength
    try { render(params) } catch (error) { fallback(error) }
  }
}
