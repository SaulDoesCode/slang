import archive from '../../../target/gloam/archive.mjs'
import { s3Lane as gait } from '../../../target/gloam/gait.mjs'
import { gallery } from './levels.js'

const up = [0, 0, 1]
export const box = (quad, tex, x, y, z, w, d, h, glow = 0) => {
  const r = x + w
  const b = y + d
  const t = z + h
  quad(tex, [x, y, t], [r, y, t], [r, b, t], [x, b, t], up, glow)
  quad(tex, [x, y, z], [r, y, z], [r, b, z], [x, b, z], [0, 0, -1], glow)
  for (const side of [0, 1]) {
    const a = side ? r : x
    const c = side ? b : y
    const sign = side ? 1 : -1
    quad(tex, [a, y, t], [a, b, t], [a, b, z], [a, y, z], [sign, 0, 0], glow)
    quad(tex, [x, c, t], [r, c, t], [r, c, z], [x, c, z], [0, sign, 0], glow)
  }
}

export const balcony = quad => {
  for (const { x, y, w, d, z, deck } of gallery) {
    box(quad, deck ? 'wood' : 'floor', x, y, deck ? z - .16 : 0, w, d, deck ? .16 : z)
    if (!deck) box(quad, 'brass', x, y, z, .025, d, .012, .16)
  }
  for (const x of [7, 8.93]) {
    box(quad, 'wood', x, 6, 2.35, .07, 4, .1)
    box(quad, 'brass', x, 6, 3.04, .07, 4, .045, .22)
    for (let y = 6; y < 10; y += .25) {
      const thick = y % 1 === 0
      box(quad, thick ? 'wood' : 'brass', x, y, 2.4, .05, thick ? .09 : .027, .65, .13)
    }
  }
  // Deep cornices and suspended brass pendant lights.
  for (const x of [5.35, 10.5, 14.5]) {
    box(quad, 'wood', x, 7.48, 4.05, .03, .03, 1.25)
    box(quad, 'brass', x - .22, 7.26, 4, .48, .48, .055, .18)
    box(quad, 'ember', x - .12, 7.36, 3.72, .28, .28, .28, .94)
    box(quad, 'brass', x - .16, 7.32, 3.66, .36, .36, .075, .27)
  }
}

const circles = new Map()
const circle = count => {
  if (!circles.has(count)) {
    const unit = 2 * Math.PI / count
    circles.set(count, Array.from({ length: count }, (_, i) => {
      const a = i * unit
      const b = (i + 1) * unit
      return [Math.cos(a), Math.sin(a), Math.cos(b), Math.sin(b),
        Math.cos((a + b) / 2), Math.sin((a + b) / 2)]
    }))
  }
  return circles.get(count)
}
const ring = (quad, tex, x, y, z, lo, hi, h, glow = 0, count = 10, dx = 0, dy = 0) => {
  for (const [a, b, c, d, nx, ny] of circle(count)) {
    quad(tex, [x + a * hi + dx, y + b * hi + dy, z + h], [x + c * hi + dx, y + d * hi + dy, z + h],
      [x + c * lo, y + d * lo, z], [x + a * lo, y + b * lo, z],
      [nx, ny, (lo - hi - dx * nx - dy * ny) / h], glow)
  }
}
const profile = (quad, name, x, y, base) => {
  for (const [tex, z, lo, hi, h, glow] of archive.forms[name]) {
    ring(quad, tex, x, y, base + z, lo, hi, h, glow)
  }
}
export const choirBell = (quad, o, z) => {
  profile(quad, 'plinth', o.x, o.y, z)
  profile(quad, 'bell', o.x, o.y, z)
}
export const brazier = (quad, o, z) => {
  const { x, y } = o
  profile(quad, 'stand', x, y, z)
  ring(quad, o.lit ? 'ember' : 'wood', x, y, z + .71, 0, .25, .045, o.lit ? .84 : 0)
}
export const watchman = (quad, g, z) => {
  const { x, y, facing, steps } = g
  const u = Math.cos(facing)
  const v = Math.sin(facing)
  const phase = 50 * ((g.lead ? 1 : 0) + steps / .94)
  const pose = (t, channel, rest = 0) => g.walking ? gait(t, channel) : rest
  const bob = pose(phase, 4)
  profile(quad, 'coat', x, y, z + bob)
  for (const side of [-1, 1]) {
    const t = phase + (side > 0 ? 50 : 0)
    const limb = (tex, offset, a, b, bottom, top, lo, hi) =>
      ring(quad, tex, x - v * offset * side + u * a, y + u * offset * side + v * a,
        z + bottom, lo, hi, top - bottom, .2, 7, u * (b - a), v * (b - a))
    const foot = pose(t, 0)
    const lift = pose(t, 1)
    const knee = foot * .5 + pose(t, 2, .055)
    const wrist = side < 0 ? pose(t, 5, .15) : pose(t, 3)
    limb('wood', .105, foot + .04, foot, lift, lift + .14, .103, .078)
    limb('iron', .105, foot, knee, lift + .14, .39 + lift * .5, .072, .089)
    limb('cloth', .105, knee, 0, .39 + lift * .5, .71 + bob, .09, .115)
    limb('wood', .29, wrist, wrist, .78 + bob, .87 + bob, .061, .067)
    limb('cloth', .29, wrist, wrist * .4 - .04, .86 + bob, 1 + bob, .076, .085)
    limb('cloth', .29, wrist * .4 - .04, 0, 1 + bob, 1.22 + bob, .085, .101)
  }
  const sway = pose(phase, 5, .15)
  const a = x + u * sway + v * .29
  const b = y + v * sway - u * .29
  z += bob
  box(quad, 'brass', a - .015, b - .015, z + .66, .03, .03, .18, .35)
  box(quad, 'ember', a - .07, b - .07, z + .53, .14, .14, .17, 1.2)
}

// All four rotations share local coordinates along and away from the climbing face.
export const moduleMesh = (quad, part, x, y, z, u, v, hanging = true) => {
  const h = part.rise / 100
  const beam = (tex, side, out, bottom, w, d, length, glow = .15) => {
    const a = u ? d : w
    const b = u ? w : d
    box(quad, tex, x + .5 + out * u - side * v - a / 2,
      y + .5 + out * v + side * u - b / 2, z + bottom, a, b, length, glow)
  }
  const rows = Math.ceil(h)
  for (let i = 0; i < rows; i++) {
    box(quad, part.skin, x, y, z + h * i / rows, 1, 1, h / rows, .12)
  }
  if (part.kind === 'block') return
  beam('brass', 0, .515, h - .065, .94, .055, .06, .36)
  if (part.kind === 'ladder') {
    for (const side of [-.29, .29]) {
      beam('wood', side, .59, 0, .07, .09, h + .1)
      beam('brass', side, .59, h, .08, .1, .105, .45)
    }
    for (let r = .15; r < h; r += .3) beam('iron', 0, .59, r, .55, .068, .056, .32)
  } else if (part.kind === 'rope') {
    beam('wood', 0, .6, h - .1, .18, .28, .1)
    if (!hanging) return
    beam('ivory', 0, .68, .08, .046, .046, h - .08, .32)
    for (let r = .1; r < h - .1; r += .35) beam('oak', 0, .68, r, .088, .088, .075, .44)
  } else if (part.kind === 'wall') {
    for (let i = 0; i * .32 + .18 < h; i++) {
      beam('ivory', i % 2 ? .17 : -.17, .53, i * .32 + .12, .25, .09, .07, .14)
    }
  } else beam('wood', 0, .536, h - .16, .94, .092, .09)
}

// The rope above the hands inclines with the swing. The tail hangs freely.
export const swungRope = (quad, grip, c) => {
  const { x, y, u, v, base, rise } = grip
  const a = x + .68 * u
  const b = y + .68 * v
  const d = c.offset || 0
  const length = Math.max(0, (rise - c.travel) / 100)
  const drop = Math.sqrt(Math.max(0, length * length - d * d))
  const z = base + rise / 100
  const tail = Math.min(c.travel, rise) / 100
  const endX = a - d * v
  const endY = b + d * u
  if (drop > .001) ring(quad, 'ivory', endX, endY, z - drop, .027, .027, drop, .32, 6, d * v, -d * u)
  if (tail > .08) ring(quad, 'ivory', endX, endY, z - drop - tail + .08, .027, .027, tail - .08, .32, 6)
  for (let t = .1; t < rise / 100 - .1; t += .35) {
    const f = t <= tail ? 1 : (rise / 100 - t) / length
    const h = z - drop * f - Math.max(0, tail - t)
    box(quad, 'oak', a - d * f * v - .044, b + d * f * u - .044, h, .088, .088, .075, .44)
  }
}
