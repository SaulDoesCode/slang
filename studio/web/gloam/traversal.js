import { s3Lane as swing } from '../../../target/gloam/swing.mjs'
import { s3Lane as climb } from '../../../target/gloam/traverse.mjs'
import { s3Lane as motion } from '../../../target/gloam/motion.mjs'
import { faces, kinds, pieceAt } from './pieces.js'
import { altitude, deck, height, surface, upper, loftAt, floorLayer, stairs } from './levels.js'

export const top = (part, y) => height(y) + part.rise / 100
export const support = (s, x, y, feet) => {
  const part = pieceAt(s, x, y)
  if (part) return top(part, y)
  const loft = loftAt(s, x, y)
  return loft && floorLayer(loft, feet) === 1 ? loft.level / 100 : surface(x, y, feet)
}
export const anchor = (s, id) => {
  const part = s.pieces[id]
  const [u, v] = faces[part.face]
  const x = id % 19 + .5
  const y = Math.floor(id / 19) + .5
  const a = x + u
  const b = y + v
  const base = height(b)
  const rise = Math.round((top(part, y) - base) * 100)
  return { x, y, a, b, u, v, base, rise, kind: kinds.indexOf(part.kind) }
}
export const grip = s => {
  if (s.crouch || s.climb) return null
  const p = s.p
  let best = .75
  let hit = null
  for (const key in s.pieces) {
    const part = s.pieces[key]
    if (part.kind === 'block') continue
    const id = +key
    const { x, y, a, b, u, v, rise, base } = anchor(s, id)
    const down = pieceAt(s, p.x, p.y) === part && !s.jump
    const d = Math.hypot(p.x - (down ? x : a), p.y - (down ? y : b))
    const facing = u * Math.cos(p.facing) + v * Math.sin(p.facing)
    if (d >= best || (!down && (facing > -.4 || Math.floor(p.x) !== Math.floor(a) ||
        Math.floor(p.y) !== Math.floor(b)))) continue
    const h = Math.round((altitude(p) + s.jump - base) * 100)
    if (!down && (h > rise || (part.kind === 'ledge' && rise - h > 180))) continue
    hit = { id, travel: down ? rise + 56 : Math.max(0, h), down }
    best = d
  }
  return hit
}
export const grab = (s, jump) => {
  if (s.climb) {
    const { u, v, rise } = anchor(s, s.climb.id)
    const speed = s.climb.speed || 0
    if (speed) {
      s.vx = -v * speed
      s.vy = u * speed
    }
    if (jump && s.climb.travel < rise) {
      s.velocity = .106
      s.vx += .115 * u
      s.vy += .115 * v
    }
    s.climb = null
    return true
  }
  const hit = grip(s)
  if (!hit || (jump && (hit.down || s.pieces[hit.id].kind !== 'ledge'))) return false
  s.climb = hit
  s.velocity = s.vx = s.vy = 0
  place(s, 0)
  return true
}
const place = (s, dir, side = 0, solid) => {
  const c = s.climb
  const { x, y, u, v, base, rise, kind } = anchor(s, c.id)
  c.travel = climb(c.travel, kind, rise, dir, 0)
  const pose = channel => climb(c.travel, kind, rise, 0, channel)
  const out = 1.1 - pose(2)
  let sway = pose(3)
  let lift = 0
  if (kind === 3 && solid) {
    // The last part of a climb pulls the player over the edge. Shorten the arc
    // as the hands approach the attachment point and stop at obstructions.
    const length = Math.max(0, (rise - c.travel) / 100)
    const limit = Math.min(1.35, length * .72)
    let speed = swing(c.speed || 0, c.offset || 0, Math.max(.25, length), -side)
    const desired = (c.offset || 0) + speed
    let offset = Math.max(-limit, Math.min(limit, desired))
    if (offset !== desired) speed *= -.22
    const edge = offset + Math.sign(offset) * .18
    const a = x + u * out - v * edge
    const b = y + v * out + u * edge
    if (solid(s, a, b) || stairs(a, b) || deck(a, b) || loftAt(s, a, b) || height(b) !== base) {
      offset = Math.sign(offset) * Math.min(limit, Math.abs(c.offset || 0))
      speed = 0
    }
    c.offset = offset
    c.speed = limit ? speed : 0
    sway = offset
    lift = length - Math.sqrt(Math.max(0, length * length - offset * offset))
  }
  const p = s.p
  p.x = x + u * out - v * sway
  p.y = y + v * out + u * sway
  p.z = support(s, p.x, p.y, base)
  s.jump = Math.max(0, base + pose(1) + lift - p.z)
  if (s.jump < 1e-8) s.jump = 0
  if ((dir > 0 && c.travel === rise + 56) || (dir < 0 && !c.travel)) s.climb = null
}
export const movePlayer = (s, input, solid, jump, land, scrape) => {
  const p = s.p
  if (s.climb) {
    const before = s.climb.travel
    const kind = s.pieces[s.climb.id].kind
    place(s, input.forward, input.side, solid)
    if (!s.climb || Math.floor(before / 48) !== Math.floor(s.climb.travel / 48)) scrape(kind)
    return
  }
  const u = Math.cos(p.facing)
  const v = Math.sin(p.facing)
  const norm = Math.max(1, Math.hypot(input.forward, input.side))
  const mode = s.crouch ? 2 : input.run ? 1 : 0
  const air = +(s.jump > 0)
  const dx = motion(s.vx, (input.forward * u - input.side * v) / norm, mode, air)
  const dy = motion(s.vy, (input.forward * v + input.side * u) / norm, mode, air)
  const feet = altitude(p) + s.jump
  // A player dropping past a lip may already overlap the piece's margin.
  // Allow separation or sliding along it, never movement back into it.
  const corner = (x, y, cx, cy) => {
    const loft = loftAt(s, x, y)
    if (loft && floorLayer(loft, feet) === 2) {
      // A slow drop may leave the trailing corner against the lip.
      const a = Math.floor(x) + .5
      const b = Math.floor(y) + .5
      return Math.max(Math.abs(cx - a), Math.abs(cy - b)) >= Math.max(Math.abs(p.x - a), Math.abs(p.y - b))
    }
    const part = pieceAt(s, x, y)
    if (!part) return !solid(s, x, y)
    if (top(part, y) <= feet + .19) return true
    const a = Math.floor(x) + .5
    const b = Math.floor(y) + .5
    const gap = (xx, yy) => Math.max(Math.abs(xx - a), Math.abs(yy - b))
    return gap(cx, cy) >= gap(p.x, p.y)
  }
  const clearBody = (x, y) => {
    const loft = loftAt(s, x, y)
    if (loft && floorLayer(loft, feet) === 2) return false
    return support(s, x, y, feet) <= feet + .19
  }
  const free = (x, y) => clearBody(x, y) &&
    !(deck(x, y) && feet > upper - 1.7 && feet < upper - .18) &&
    !(y >= 6 && y < 10 && deck(p.x, p.y) && (x < 7.1 || x > 8.9) &&
      altitude(p) === upper && feet < upper + .68) &&
    corner(x - .18, y - .18, x, y) && corner(x + .18, y - .18, x, y) &&
    corner(x - .18, y + .18, x, y) && corner(x + .18, y + .18, x, y)
  s.vx = free(p.x + dx, p.y) ? dx : 0
  p.x += s.vx
  s.vy = free(p.x, p.y + dy) ? dy : 0
  p.y += s.vy
  const floor = support(s, p.x, p.y, feet)
  if (!s.jump && !s.velocity && feet - floor > .2) s.velocity = -.012
  p.z = floor
  if (s.velocity || s.jump) {
    const loft = loftAt(s, p.x, p.y)
    const over = loft ? loft.level / 100 : deck(p.x, p.y) ? upper : 0
    const ceiling = floor < over ? over - .16 : 5.3
    s.jump = jump(feet * 100, s.velocity, floor, ceiling)
    s.velocity -= .012
    if (!s.jump) {
      land(Math.max(4.5, -s.velocity * 25))
      s.velocity = 0
    }
  }
}
