import { index } from './pieces.js'
import { s3Lane as layer } from '../../../target/gloam/layer.mjs'
import { s3Lane as route } from '../../../target/gloam/route.mjs'
import archive from '../../../target/gloam/archive.mjs'
export const { gallery } = archive
export const height = y => Math.min(4, Math.max(0, Math.floor(y) - 9)) * .18
export const altitude = p => p.z ?? height(p.y)
export const stairs = (x, y) => y >= 5 && y < 6 && x >= 3 && x < 7
export const deck = (x, y) => x >= 7 && x < 9 && y >= 5 && y < 10
export const upper = gallery[16].z
export const loftAt = (s, x, y) => s.lofts[index(x, y)]
export const floorLayer = (loft, feet) => layer(feet * 100, loft.level, 162)
export const onLoft = (s, p) => {
  const loft = loftAt(s, p.x, p.y)
  return !!loft && altitude(p) === loft.level / 100
}
export const surface = (x, y, feet) => {
  if (stairs(x, y)) return gallery[Math.floor((x - 3) * 4)].z
  if (deck(x, y) && feet >= upper - .18) return upper
  return height(y)
}
export const blocked = (x, y, z) => {
  if (deck(x, y)) return z >= upper - .16 && z <= upper
  return stairs(x, y) && z < surface(x, y, 0)
}
export const intersects = (a, b, from, to, s) => {
  const n = Math.ceil(Math.hypot(a.x - b.x, a.y - b.y, from - to) * 20)
  for (let i = 1; i < n; i++) {
    const t = i / n
    const x = a.x + (b.x - a.x) * t
    const y = a.y + (b.y - a.y) * t
    const z = from + (to - from) * t
    if (blocked(x, y, z)) return true
    const loft = s && loftAt(s, x, y)
    if (loft && z <= loft.level / 100 && z >= loft.level / 100 - .16) return true
  }
  return false
}
// The upper route is L-shaped. Only the west landing joins the lower graph.
const landing = { x: 2.65, y: 5.5 }
const corner = { x: 7.55, y: 5.5 }
const zone = p => stairs(p.x, p.y) ? 1 : deck(p.x, p.y) && altitude(p) >= upper - .01 ? 2 : 0
export const waypoint = (g, dest, lower) => {
  const code = route(zone(g), zone(dest), Math.hypot(g.x - landing.x, g.y - landing.y),
    Math.abs(g.y - corner.y), g.x - corner.x)
  if (!code) return lower(g, dest)
  if (code === 1) return lower(g, landing)
  if (code === 2) return corner
  return code === 3 ? dest : landing
}

// Propagate lamp strength along connected tiles at the same elevation.
// Share one field between the workshop, mesh and detection calculation.
const lighting = new WeakMap()
export const loftLight = (s, x, y) => {
  let cache = lighting.get(s)
  if (!cache || cache.revision !== s.revision) {
    const values = new Uint8Array(19 * 15)
    const queue = []
    for (const key in s.lofts) {
      if (s.lofts[key].lamp) {
        values[key] = 15
        queue.push(+key)
      }
    }
    for (const k of queue) {
      const light = values[k] - 5
      if (light <= 0) continue
      for (const n of [k + 1, k - 1, k + 19, k - 19]) {
        if (s.lofts[n]?.level !== s.lofts[k].level || values[n] >= light) continue
        values[n] = light
        queue.push(n)
      }
    }
    cache = { revision: s.revision, values }
    lighting.set(s, cache)
  }
  return cache.values[index(x, y)]
}
