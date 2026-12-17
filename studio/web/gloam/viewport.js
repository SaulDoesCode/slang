// Orbit camera and depth-tested picking share the software renderer's clipped triangles.
import { artwork } from './art.js'
import { textureSheet, structures } from './hall.js'
import { refreshTiles } from './finishes.js'
import { software } from './software.js'
import { box, brazier, choirBell, watchman } from './models.js'
import { height, altitude, stairs, deck, upper, surface } from './levels.js'
import { index, kinds, faces } from './pieces.js'
import { plan, masonry } from './world.js'

const clamp = (x, lo, hi) => Math.max(lo, Math.min(hi, x))
const width = 800
const heightPx = 712
const focal = 695
const home = { x: 6.5, y: 6.3, yaw: -1.09, tilt: .83, distance: 13 }

export const viewport = canvas => {
  const sheet = textureSheet(artwork())
  const frame = document.createElement('canvas')
  const ctx = canvas.getContext('2d')
  const hits = new Uint16Array(width * heightPx)
  const tags = new Uint16Array(32768)
  const data = new Float32Array(tags.length * 36)
  const render = software(frame, sheet.pixels, { width, height: heightPx, focal, hits, tags })
  const cam = { ...home }
  let previous, version, palette, offset, tag, camera, lastLayer
  const mark = (i, high) => { tag = i + 1 + (high ? 512 : 0) }
  const put = (p, u, v, n, glow) => {
    data.set(p, offset)
    data[offset + 3] = u
    data[offset + 4] = v
    data.set(n, offset + 5)
    data[offset + 8] = glow
    offset += 9
  }
  const quad = (name, a, b, c, d, n, glow = 0) => {
    const [l, t, r, bottom] = sheet.regions[name]
    const i = index((a[0] + c[0]) / 2, (a[1] + c[1]) / 2)
    tags[offset / 36] = tag || i + 1
    put(a, l, t, n, glow)
    put(b, r, t, n, glow)
    put(c, r, bottom, n, glow)
    put(d, l, bottom, n, glow)
  }
  const build = (s, ground) => {
    const next = JSON.stringify(s.finishes)
    if (next !== palette) {
      refreshTiles(sheet, s.finishes)
      palette = next
    }
    offset = 0
    plan.forEach((row, y) => [...row].forEach((k, x) => {
      const i = index(x, y)
      const z = height(y)
      mark(i)
      if (masonry(s, x, y)) {
        const outer = !x || !y || x === 18 || y === 14
        const h = k === 'X' || k === 'D' ? 2.2 : outer ? .38 : 1.34
        if (s.walls[i] !== 'shelf') {
          box(quad, s.paint[i] || (k === '.' || k === 'L' ? '#' : k), x, y, z - .16, 1, 1, h + .16)
          box(quad, 'iron', x, y, z + h, 1, 1, .045)
        }
        return
      }
      const tex = s.paint[i] || { s: 'floor', c: 'rug', m: 'metal' }[s.floor[y][x]]
      box(quad, tex, x + .008, y + .008, z - .2, .984, .984, .2)
      if (ground && stairs(x, y)) box(quad, 'brass', x, y, z, 1, 1, .018)
    }))
    tag = 0
    structures(s, quad, ground, mark)
    for (const o of s.objects) {
      if (o.taken) continue
      mark(index(o.x, o.y))
      if (o.kind === 'L') {
        brazier(quad, o, altitude(o))
        if (o.lit) box(quad, 'ember', o.x - .095, o.y - .095, altitude(o) + .75, .19, .19, o.low ? .1 : .32, 1)
      }
      if (o.kind === 'B') choirBell(quad, o, altitude(o))
      if (o.kind === 'K') box(quad, 'brass', o.x - .18, o.y - .06, .25, .36, .12, .14, .9)
    }
    for (const g of s.guards) {
      if (ground && altitude(g) >= upper) continue
      mark(index(g.x, g.y))
      watchman(quad, g, altitude(g))
    }
    previous = s
    version = s.revision
    lastLayer = ground
  }
  const project = (x, y, z) => {
    const [px, py, pz, , u, v, cp, sp] = camera
    const f = (x - px) * u + (y - py) * v
    const d = f * cp + (z - pz) * sp
    if (d < .04) return null
    return [width / 2 + ((y - py) * u - (x - px) * v) * focal / d,
      heightPx / 2 + (f * sp - (z - pz) * cp) * focal / d]
  }
  const draw = (s, ground) => {
    if (s !== previous || s.revision !== version || ground !== lastLayer) build(s, ground)
    const u = Math.cos(cam.yaw)
    const v = Math.sin(cam.yaw)
    const cp = Math.cos(cam.tilt)
    const sp = -Math.sin(cam.tilt)
    camera = [cam.x - cam.distance * cp * u, cam.y - cam.distance * cp * v,
      .7 - cam.distance * sp, 0, u, v, cp, sp]
    render(data, 0, offset, camera)
  }
  const label = (p, text, color, z = altitude(p)) => {
    const xy = project(p.x, p.y, z + .45)
    if (!xy) return
    ctx.fillStyle = '#0b0e18'
    ctx.beginPath()
    ctx.arc(...xy, 14, 0, Math.PI * 2)
    ctx.fill()
    ctx.strokeStyle = color
    ctx.lineWidth = 2
    ctx.stroke()
    ctx.font = 'bold 16px monospace'
    ctx.fillStyle = color
    ctx.textAlign = 'center'
    ctx.fillText(text, xy[0], xy[1] + 5)
  }
  const overlay = (s, hit, tool, rise, face, pin) => {
    ctx.drawImage(frame, 0, 0)
    label(s.p, 'P', '#7efbe9')
    if (pin) label(pin, '⚑', '#fff1ac')
    for (const o of s.objects) if (!o.taken && 'KBX'.includes(o.kind)) label(o, o.kind, '#ffd187')
    if (tool.startsWith('watch')) s.guards[+tool.at(-1)].route.forEach((p, i) => label(p, i + 1, '#ffac75'))
    if (!hit) return
    const { x, y, high } = hit
    const i = index(x, y)
    const base = height(y)
    const z = tool === 'loft' ? rise / 100 : kinds.includes(tool) ? base + rise / 100 :
      high && s.lofts[i] ? s.lofts[i].level / 100 : s.pieces[i] ? base + s.pieces[i].rise / 100 :
        deck(x, y) && !lastLayer ? upper : surface(x, y, 0)
    const corners = h => [[x, y], [x + 1, y], [x + 1, y + 1], [x, y + 1]].map(([a, b]) => project(a, b, h))
    const bottom = corners(base)
    const top = corners(z)
    if ([...bottom, ...top].some(p => !p)) return
    ctx.lineWidth = 2
    ctx.strokeStyle = '#ffdf8a'
    ctx.fillStyle = '#ffd77645'
    ctx.beginPath()
    for (const p of top) ctx.lineTo(...p)
    ctx.closePath()
    ctx.fill()
    ctx.stroke()
    ctx.beginPath()
    for (let j = 0; j < 4; j++) {
      ctx.moveTo(...bottom[j])
      ctx.lineTo(...top[j])
      ctx.moveTo(...bottom[j])
      ctx.lineTo(...bottom[(j + 1) % 4])
    }
    ctx.stroke()
    if (kinds.includes(tool) && tool !== 'block') {
      const [u, v] = faces[face]
      label({ x: x + .5 + u, y: y + .5 + v }, '↥', '#93f3dc', base)
    }
  }
  const pick = e => {
    const r = canvas.getBoundingClientRect()
    const x = Math.floor((e.clientX - r.left) * width / r.width)
    const y = Math.floor((e.clientY - r.top) * heightPx / r.height)
    if (x < 0 || y < 0 || x >= width || y >= heightPx) return null
    const id = hits[y * width + x]
    if (!id) return null
    const i = (id - 1) % 512
    return { x: i % 19, y: Math.floor(i / 19), high: id > 512 }
  }
  const drag = (dx, dy, pan) => {
    if (pan) {
      const k = cam.distance / canvas.clientWidth
      cam.x = clamp(cam.x + k * (dx * Math.sin(cam.yaw) + dy * Math.cos(cam.yaw)), 0, 19)
      cam.y = clamp(cam.y + k * (-dx * Math.cos(cam.yaw) + dy * Math.sin(cam.yaw)), 0, 15)
    } else {
      cam.yaw -= dx * .009
      cam.tilt = clamp(cam.tilt + dy * .006, .19, 1.54)
    }
  }
  const zoom = factor => { cam.distance = clamp(cam.distance * factor, 3, 29) }
  return { draw, overlay, pick, drag, zoom, reset: () => Object.assign(cam, home) }
}
