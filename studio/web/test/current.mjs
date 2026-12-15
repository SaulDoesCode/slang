// Readback belongs to this test. The game presents directly to a WebGPU canvas.
export const checkCurrent = async ({ code, js, frames }) => {
  const { s3Pixel } = await import('data:text/javascript,' + encodeURIComponent(js))
  const device = await (await navigator.gpu.requestAdapter()).requestDevice()
  const start = performance.now()
  try {
    const format = 'rgba8unorm'
    const module = device.createShaderModule({ code })
    const pipeline = await device.createRenderPipelineAsync({
      layout: 'auto',
      vertex: { module, entryPoint: 's3_vertex' },
      fragment: { module, entryPoint: 's3_fragment', targets: [{ format }] }
    })
    const compileMs = performance.now() - start
    const buffer = device.createBuffer({ size: 16, usage: GPUBufferUsage.UNIFORM | GPUBufferUsage.COPY_DST })
    const group = device.createBindGroup({
      layout: pipeline.getBindGroupLayout(0),
      entries: [{ binding: 0, resource: { buffer } }]
    })
    let pixels = 0
    const samples = []
    for (const { width, height, values, rows } of frames) {
      const params = new Float32Array(values)
      const size = [width, height]
      const texture = device.createTexture({
        size, format, usage: GPUTextureUsage.RENDER_ATTACHMENT | GPUTextureUsage.COPY_SRC
      })
      const bytesPerRow = Math.ceil(width / 64) * 256
      const read = device.createBuffer({ size: height * bytesPerRow, usage: GPUBufferUsage.COPY_DST | GPUBufferUsage.MAP_READ })
      const render = copy => {
        device.queue.writeBuffer(buffer, 0, params)
        const encoder = device.createCommandEncoder()
        const pass = encoder.beginRenderPass({
          colorAttachments: [{ view: texture.createView(), loadOp: 'clear', clearValue: [0, 0, 0, 0], storeOp: 'store' }]
        })
        pass.setPipeline(pipeline)
        pass.setBindGroup(0, group)
        pass.draw(3)
        pass.end()
        if (copy) encoder.copyTextureToBuffer({ texture }, { buffer: read, bytesPerRow }, size)
        device.queue.submit([encoder.finish()])
      }
      render(true)
      await read.mapAsync(GPUMapMode.READ)
      const data = new Uint8Array(read.getMappedRange())
      for (let y = 0; y < height; y++) {
        const ref = rows[y]
        for (let x = 0; x < width; x++) {
          const i = y * bytesPerRow + x * 4
          const rgb = data[i] * 65536 + data[i + 1] * 256 + data[i + 2]
          const cpu = s3Pixel(x, y, params)
          if (rgb !== cpu || data[i + 3] !== 255 || (ref && ref[x] !== cpu)) {
            throw new Error(`Pixel ${x},${y} GPU ${rgb} CPU ${cpu} Slang ${ref?.[x]}`)
          }
          pixels++
        }
      }
      read.destroy()
      if (width === 420) {
        const t = performance.now()
        for (let i = 0; i < 30; i++) {
          params[0] = i / 2
          render(false)
        }
        await device.queue.onSubmittedWorkDone()
        samples.push((performance.now() - t) / 30)
      }
      texture.destroy()
    }
    const cpuMs = []
    const params = new Float32Array([0, 164, 140, 12])
    for (const step of [1, 2]) {
      const times = []
      const data = new Uint32Array(420 * 320 / step ** 2)
      for (let i = 0; i < 24; i++) {
        const start = performance.now()
        params[0] = i / 2
        let index = 0
        for (let y = 0; y < 320; y += step) {
          for (let x = 0; x < 420; x += step) data[index++] = s3Pixel(x, y, params)
        }
        if (i >= 4) times.push(performance.now() - start)
      }
      cpuMs.push(times.sort((a, b) => a - b)[10])
    }
    return { pixels, compileMs, gpuBatchMsPerFrame: samples, cpuMs }
  } finally {
    device.destroy()
  }
}
