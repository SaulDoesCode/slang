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

const ring = (quad, tex, x, y, z, lo, hi, h, glow = 0, count = 10) => {
  for (let i = 0; i < count; i++) {
    const a = i * 2 * Math.PI / count
    const b = (i + 1) * 2 * Math.PI / count
    const point = (t, r, dz) => [x + r * Math.cos(t), y + r * Math.sin(t), z + dz]
    quad(tex, point(a, hi, h), point(b, hi, h), point(b, lo, 0), point(a, lo, 0),
      [Math.cos((a + b) / 2), Math.sin((a + b) / 2), (lo - hi) / h], glow)
  }
}
export const brazier = (quad, o, z) => {
  const { x, y } = o
  ring(quad, 'wood', x, y, z, .19, .11, .09)
  ring(quad, 'brass', x, y, z + .09, .12, .06, .09, .14)
  ring(quad, 'wood', x, y, z + .18, .06, .046, .36)
  ring(quad, 'brass', x, y, z + .54, .07, .23, .13, .17)
  ring(quad, 'wood', x, y, z + .67, .23, .24, .06)
  ring(quad, 'brass', x, y, z + .73, .25, .25, .025, .32)
  ring(quad, o.lit ? 'ember' : 'wood', x, y, z + .71, 0, .25, .045, o.lit ? .84 : 0)
}
export const watchman = (quad, g, z) => {
  const { x, y, facing, steps } = g
  const u = Math.cos(facing)
  const v = Math.sin(facing)
  for (const side of [-1, 1]) {
    const foot = side * Math.sin(steps * Math.PI * 2) * .09
    const a = x - v * side * .105 + u * foot
    const b = y + u * side * .105 + v * foot
    ring(quad, 'wood', a, b, z, .08, .09, .51, .12, 6)
    ring(quad, 'cloth', x - v * side * .239, y + u * side * .239, z + .75, .075, .106, .46, .19)
  }
  ring(quad, 'cloth', x, y, z + .31, .32, .19, .56, .19)
  ring(quad, 'brass', x, y, z + .86, .205, .21, .055, .32)
  ring(quad, 'cloth', x, y, z + .91, .21, .28, .34, .18)
  ring(quad, 'iron', x, y, z + 1.25, .33, .126, .12, .3)
  ring(quad, 'wood', x, y, z + 1.37, .11, .16, .16, .15)
  ring(quad, 'brass', x, y, z + 1.52, .19, .19, .026, .46)
  ring(quad, 'iron', x, y, z + 1.545, .173, 0, .14, .37)
  const a = x + u * .17 + v * .31
  const b = y + v * .17 - u * .31
  box(quad, 'brass', a - .015, b - .015, z + .66, .03, .03, .18, .35)
  box(quad, 'ember', a - .07, b - .07, z + .53, .14, .14, .17, 1.2)
}
