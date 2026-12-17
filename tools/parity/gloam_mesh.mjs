// Count and time geometry generation only. No rasterization, driver or GPU timing.
import { start } from '../../studio/web/gloam/world.js'
import { watchman, brazier, choirBell } from '../../studio/web/gloam/models.js'
import { altitude } from '../../studio/web/gloam/levels.js'

const scene = start()
const buffer = new Float32Array(32768 * 36)
let offset = 0
const quad = (name, a, b, c, d, n, glow) => {
  for (const p of [a, b, c, d]) {
    buffer.set(p, offset)
    buffer[offset + 3] = name.length
    buffer[offset + 4] = 0
    buffer.set(n, offset + 5)
    buffer[offset + 8] = glow
    offset += 9
  }
}
const sample = (fixtures, count) => {
  const t = performance.now()
  for (let i = 0; i < count; i++) {
    offset = 0
    if (fixtures) {
      for (const o of scene.objects) {
        if (o.kind === 'L') brazier(quad, o, altitude(o))
        if (o.kind === 'B') choirBell(quad, o, altitude(o))
      }
    }
    for (const g of scene.guards) {
      g.walking = true
      g.steps = i % 94 / 100
      watchman(quad, g, altitude(g))
    }
  }
  return (performance.now() - t) * 1000 / count
}
for (const fixtures of [true, false]) {
  sample(fixtures, 80)
  const times = Array.from({ length: 7 }, () => sample(fixtures, 180)).sort((a, b) => a - b)
  console.log(fixtures ? 'Rebuild fixtures' : 'Cached fixtures', offset / 9,
    'vertices', offset * 4, 'bytes', times[3].toFixed(1), 'median us/frame', buffer[offset - 1])
}
