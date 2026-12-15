// Atlas regions are [x, y, width, height]. Each instance holds two affine
// axes, a center, the source rectangle and opacity, in painter's order.
const stride = 11
export const spriteBatch = (capacity, atlas) => {
  const data = new Float32Array(capacity * stride)
  let count = 0
  const add = (region, x, y, width, height, alpha = 1, angle = 0) => {
    if (count >= capacity) throw new RangeError('Sprite batch full')
    const i = count++ * stride
    const c = Math.cos(angle)
    const s = Math.sin(angle)
    data[i] = width * c
    data[i + 1] = width * s
    data[i + 2] = -height * s
    data[i + 3] = height * c
    data[i + 4] = x
    data[i + 5] = y
    data.set(region, i + 6)
    data[i + 10] = alpha
  }
  const paint = ctx => {
    ctx.save()
    for (let i = 0; i < count * stride; i += stride) {
      ctx.setTransform(data[i], data[i + 1], data[i + 2], data[i + 3], data[i + 4], data[i + 5])
      ctx.globalAlpha = data[i + 10]
      ctx.drawImage(atlas, data[i + 6], data[i + 7], data[i + 8], data[i + 9], -0.5, -0.5, 1, 1)
    }
    ctx.restore()
  }
  const prepare = async (device, canvas) => {
    const ctx = canvas.getContext('webgpu')
    const format = navigator.gpu.getPreferredCanvasFormat()
    ctx.configure({ device, format, alphaMode: 'premultiplied' })
    const module = device.createShaderModule({ code: `
      @group(0) @binding(0) var sheet: texture_2d<f32>;
      @group(0) @binding(1) var linear: sampler;
      struct Vertex {
        @builtin(position) pos: vec4f,
        @location(0) uv: vec2f,
        @location(1) opacity: f32,
      }
      @vertex fn sprite(@builtin(vertex_index) id: u32, @location(0) axes: vec4f,
          @location(1) center: vec2f, @location(2) rect: vec4f, @location(3) opacity: f32) -> Vertex {
        let corner = vec2f(f32(id & 1u), f32(id >> 1u));
        let p = center + mat2x2f(axes.xy, axes.zw) * (corner - 0.5);
        let clip = p / vec2f(${canvas.width}, ${canvas.height}) * vec2f(2,-2) + vec2f(-1,1);
        let uv = (rect.xy + corner * rect.zw) / vec2f(textureDimensions(sheet));
        return Vertex(vec4f(clip,0,1), uv, opacity);
      }
      @fragment fn color(v: Vertex) -> @location(0) vec4f {
        return textureSample(sheet, linear, v.uv) * v.opacity;
      }` })
    const blend = { srcFactor: 'one', dstFactor: 'one-minus-src-alpha' }
    const pipeline = await device.createRenderPipelineAsync({
      label: 'Slang sprites',
      layout: 'auto',
      primitive: { topology: 'triangle-strip' },
      vertex: {
        module, entryPoint: 'sprite',
        buffers: [{ arrayStride: stride * 4, stepMode: 'instance', attributes: [
          { shaderLocation: 0, format: 'float32x4', offset: 0 },
          { shaderLocation: 1, format: 'float32x2', offset: 16 },
          { shaderLocation: 2, format: 'float32x4', offset: 24 },
          { shaderLocation: 3, format: 'float32', offset: 40 }
        ] }]
      },
      fragment: { module, entryPoint: 'color', targets: [{ format, blend: { color: blend, alpha: blend } }] }
    })
    const size = [atlas.width, atlas.height]
    const texture = device.createTexture({
      size, format: 'rgba8unorm',
      usage: GPUTextureUsage.TEXTURE_BINDING | GPUTextureUsage.COPY_DST | GPUTextureUsage.RENDER_ATTACHMENT
    })
    device.queue.copyExternalImageToTexture({ source: atlas }, { texture, premultipliedAlpha: true }, size)
    const group = device.createBindGroup({
      layout: pipeline.getBindGroupLayout(0),
      entries: [
        { binding: 0, resource: texture.createView() },
        { binding: 1, resource: device.createSampler({ minFilter: 'linear', magFilter: 'linear' }) }
      ]
    })
    const buffer = device.createBuffer({
      size: data.byteLength, usage: GPUBufferUsage.VERTEX | GPUBufferUsage.COPY_DST
    })
    return () => {
      const encoder = device.createCommandEncoder()
      const pass = encoder.beginRenderPass({
        label: 'Slang sprites',
        colorAttachments: [{ view: ctx.getCurrentTexture().createView(), loadOp: 'clear',
          clearValue: [0, 0, 0, 0], storeOp: 'store' }]
      })
      if (count) {
        device.queue.writeBuffer(buffer, 0, data, 0, count * stride)
        pass.setPipeline(pipeline)
        pass.setBindGroup(0, group)
        pass.setVertexBuffer(0, buffer)
        pass.draw(4, count)
      }
      pass.end()
      device.queue.submit([encoder.finish()])
    }
  }
  return { add, paint, prepare, clear: () => { count = 0 }, get count () { return count } }
}
