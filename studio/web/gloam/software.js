// Perspective-correct rasterization for machines without either graphics API.
// Clip convex faces against the near plane before projection.
export const software = (canvas, pixels, editor) => {
  const width = canvas.width = editor ? editor.width : 480
  const height = canvas.height = editor ? editor.height : 270
  const ctx = canvas.getContext('2d', { alpha: false })
  const focal = editor ? editor.focal : 246
  let tag = 0
  const frame = ctx.createImageData(width, height)
  const rgb = frame.data
  const depth = new Float32Array(width * height)
  const vertices = Array.from({ length: 4 }, () => new Float64Array(8))
  const clipped = Array.from({ length: 6 }, () => new Float64Array(8))
  const triangle = (a, b, c) => {
    const x0 = Math.max(0, Math.ceil(Math.min(a[0], b[0], c[0])))
    const y0 = Math.max(0, Math.ceil(Math.min(a[1], b[1], c[1])))
    const x1 = Math.min(width - 1, Math.floor(Math.max(a[0], b[0], c[0])))
    const y1 = Math.min(height - 1, Math.floor(Math.max(a[1], b[1], c[1])))
    if (x0 > x1 || y0 > y1) return
    const bx = b[0] - a[0]
    const by = b[1] - a[1]
    const cx = c[0] - a[0]
    const cy = c[1] - a[1]
    const det = bx * cy - by * cx
    if (Math.abs(det) < 1e-6) return
    for (let y = y0; y <= y1; y++) {
      for (let x = x0; x <= x1; x++) {
        const v = ((x - a[0]) * cy - (y - a[1]) * cx) / det
        const w = ((y - a[1]) * bx - (x - a[0]) * by) / det
        const u = 1 - v - w
        if (u < -1e-6 || v < -1e-6 || w < -1e-6) continue
        const index = y * width + x
        const iz = a[2] * u + b[2] * v + c[2] * w
        if (iz <= depth[index]) continue
        const z = 1 / iz
        const tx = (a[3] * u + b[3] * v + c[3] * w) * z | 0
        const ty = (a[4] * u + b[4] * v + c[4] * w) * z | 0
        const k = (ty * 512 + tx) * 4
        if (pixels[k + 3] < 128) continue
        depth[index] = iz
        if (editor) editor.hits[index] = tag
        for (let j = 0; j < 3; j++) {
          const gain = (a[j + 5] * u + b[j + 5] * v + c[j + 5] * w) * z
          rgb[index * 4 + j] = pixels[k + j] * gain + (j + 1) * (3 + Math.min(z, 10))
        }
      }
    }
  }
  let field
  return (data, start, end, cam, lights) => {
    if (lights) field = lights
    depth.fill(0)
    if (editor) {
      editor.hits.fill(0)
      new Uint32Array(rgb.buffer).fill(0xff1c130d)
    } else rgb.fill(0)
    const [x, y, z, lamp, u, v, cp, sp, flicker] = cam
    for (let i = 0; i < end; i += 36) {
      if (editor) tag = editor.tags[i / 36]
      let visible = false
      for (let j = 0; j < 4; j++) {
        const t = vertices[j]
        const k = i + j * 9
        const dx = data[k] - x
        const dy = data[k + 1] - y
        const dz = data[k + 2] - z
        const f = dx * u + dy * v
        t[0] = dy * u - dx * v
        t[1] = f * sp - dz * cp
        t[2] = f * cp + dz * sp
        if (t[2] >= .035) visible = true
        t[3] = data[k + 3]
        t[4] = data[k + 4]
        if (editor) {
          const gain = .72 + .27 * data[k + 7] + .16 * data[k + 5] - .09 * data[k + 6] + data[k + 8] * .55
          t[5] = gain
          t[6] = gain
          t[7] = gain * 1.06
          continue
        }
        const ix = Math.floor((data[k] + data[k + 5] * .14) * 8)
        const iy = Math.floor((data[k + 1] + data[k + 6] * .14) * 8)
        const d = dx * dx + dy * dy + dz * dz
        const heat = lamp / (1 + d) + field[iy * 152 + ix] * flicker * Math.max(0, 1 - .42 * Math.abs(data[k + 2] - .85))
        const fade = 1 / (1 + .042 * d)
        t[5] = data[k + 8] + (.21 + 1.34 * heat) * fade
        t[6] = data[k + 8] + (.32 + .65 * heat) * fade
        t[7] = data[k + 8] + (.49 + .19 * heat) * fade
      }
      if (!visible) continue
      let n = 0
      for (let j = 0; j < 4; j++) {
        const a = vertices[(j + 3) % 4]
        const b = vertices[j]
        if ((a[2] < .035) !== (b[2] < .035)) {
          const t = (.035 - a[2]) / (b[2] - a[2])
          const q = clipped[n++]
          for (let k = 0; k < 8; k++) q[k] = a[k] + t * (b[k] - a[k])
        }
        if (b[2] >= .035) clipped[n++].set(b)
      }
      for (let j = 0; j < n; j++) {
        const q = clipped[j]
        q[2] = 1 / q[2]
        q[0] = width / 2 + q[0] * focal * q[2]
        q[1] = height / 2 + q[1] * focal * q[2]
        for (let k = 3; k < 8; k++) q[k] *= q[2]
      }
      for (let j = 2; j < n; j++) triangle(clipped[0], clipped[j - 1], clipped[j])
    }
    for (let k = 3; k < rgb.length; k += 4) rgb[k] = 255
    ctx.putImageData(frame, 0, 0)
  }
}
