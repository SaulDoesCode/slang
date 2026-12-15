import archive from '../../../target/gloam/archive.mjs'
export const { gallery } = archive
export const height = y => Math.min(4, Math.max(0, Math.floor(y) - 9)) * .18
export const altitude = p => p.z ?? height(p.y)
export const stairs = (x, y) => y >= 5 && y < 6 && x >= 3 && x < 7
export const deck = (x, y) => x >= 7 && x < 9 && y >= 5 && y < 10
export const upper = gallery[16].z
export const surface = (x, y, feet) => {
  if (stairs(x, y)) return gallery[Math.floor((x - 3) * 4)].z
  if (deck(x, y) && feet >= upper - .18) return upper
  return height(y)
}
export const blocked = (x, y, z) => {
  if (deck(x, y)) return z >= upper - .16 && z <= upper
  return stairs(x, y) && z < surface(x, y, 0)
}
export const intersects = (a, b, from, to) => {
  const n = Math.ceil(Math.hypot(a.x - b.x, a.y - b.y, from - to) * 20)
  for (let i = 1; i < n; i++) {
    const t = i / n
    if (blocked(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, from + (to - from) * t)) return true
  }
  return false
}
// The upper route is L-shaped. Only the west landing joins the lower graph.
const landing = { x: 2.65, y: 5.5 }
const corner = { x: 7.55, y: 5.5 }
export const waypoint = (g, dest, lower) => {
  const high = p => stairs(p.x, p.y) || (deck(p.x, p.y) && altitude(p) >= upper - .01)
  if (!high(g) && !high(dest)) return lower(g, dest)
  if (!high(g)) {
    if (Math.hypot(g.x - landing.x, g.y - landing.y) > .42) return lower(g, landing)
    return stairs(dest.x, dest.y) ? dest : corner
  }
  if (stairs(g.x, g.y)) {
    if (!high(dest)) return landing
    return stairs(dest.x, dest.y) ? dest : corner
  }
  if (high(dest) && !stairs(dest.x, dest.y)) return dest
  if (Math.abs(g.y - corner.y) > .18 || g.x > corner.x + .18) return corner
  return high(dest) ? dest : landing
}
