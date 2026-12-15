import { hall } from './hall.js'
import { artwork, held } from './art.js'
import { clear, plan, tile } from './world.js'

const W = 480
const H = 270
const F = 246
const stride = plan[0].length * 8
// Cache the strongest visible fire per eighth-tile, rebuilding on switches.
const lights = new Float32Array(stride * plan.length * 8)
const bake = s => {
  lights.fill(0)
  for (const o of s.objects) {
    if (!o.lit) continue
    for (let iy = -30; iy <= 30; iy++) {
      for (let ix = -30; ix <= 30; ix++) {
        const x = o.x + ix / 8
        const y = o.y + iy / 8
        const value = (o.low ? .75 : 1.6) - Math.hypot(ix, iy) / 18
        const i = (y * stride + x) * 8
        if (value > lights[i] && x > 0 && y > 0 && x < 19 && y < 15 && clear(s, o, { x, y })) lights[i] = value
      }
    }
  }
}
export const renderer = canvas => {
  const ctx = canvas.getContext('2d')
  ctx.imageSmoothingEnabled = false
  const art = artwork()
  const { tiles, sprites, flames } = art
  const mesh = document.getElementById('mesh')
  const backend = document.getElementById('backend')
  let gpu, current, previous, version, door, failed
  const fallback = e => {
    console.warn('Using software renderer', e)
    failed = true
    gpu = null
    mesh.hidden = true
    backend.textContent = 'CPU'
    if (current) draw(current, performance.now())
  }
  hall(mesh, art, fallback).then(render => {
    if (!render || failed) return
    gpu = render
    mesh.hidden = false
    backend.textContent = 'WebGPU'
    previous = null
    draw(current, performance.now())
  }).catch(fallback)
  const hands = [held(false), held(true, false), held(true, true)]
  const depth = new Float32Array(W)
  const frame = ctx.createImageData(W, H)
  const rgb = frame.data
  rgb.fill(255)
  let lamps = ''
  let lamp = 0
  let flicker = 1
  const shade = (i, tex, k, x, y, d, gain, glow = 0) => {
    const l = lights[(y * 8 | 0) * stride + (x * 8 | 0)] * flicker + lamp / (1 + d * d)
    const fade = gain / (1 + .032 * d * d)
    const fog = Math.min(1, d * .105)
    rgb[i] = 5 + fog * 10 + tex[k] * ((.29 + l * 1.23) * fade + glow)
    rgb[i + 1] = 6 + fog * 22 + tex[k + 1] * ((.41 + l * .62) * fade + glow)
    rgb[i + 2] = 13 + fog * 33 + tex[k + 2] * ((.58 + l * .21) * fade + glow)
  }
  const draw = (s, time) => {
    current = s
    const key = s.objects.map(o => o.lit ? o.low ? 2 : 1 : 0).join('')
    const dirty = s !== previous || s.revision !== version || s.open !== door || key !== lamps
    if (dirty) {
      bake(s)
      previous = s
      version = s.revision
      door = s.open
      lamps = key
    }
    flicker = 1 + .035 * Math.sin(time * .013) + .022 * Math.sin(time * .021)
    lamp = s.lamp ? 3 : 0
    const { x, y, facing } = s.p
    const u = Math.cos(facing)
    const v = Math.sin(facing)
    const eye = (s.crouch ? .53 : .9) + .018 * Math.sin(s.steps * Math.PI * 2)
    if (gpu) {
      try {
        gpu(s, time, lights, dirty, eye, flicker)
        ctx.clearRect(0, 0, W, H)
        hand(s)
      } catch (e) { fallback(e) }
      return
    }
    const mid = H / 2 + Math.round(s.p.pitch * 125)
    for (let j = 0; j < H; j++) {
      const floor = j >= mid
      const d = F * (floor ? eye + s.jump : 2 - eye - s.jump) / Math.abs(j + .5 - mid)
      const dx = -v * d / F
      const dy = u * d / F
      let a = x + u * d - dx * W / 2
      let b = y + v * d - dy * W / 2
      for (let i = j * W * 4, end = i + W * 4; i < end; i += 4, a += dx, b += dy) {
        if (a < 0 || b < 0 || a >= 19 || b >= 15) continue
        const surface = floor && s.floor[b | 0][a | 0]
        const k = ((a * 64 & 63) + (b * 64 & 63) * 64) * 4
        shade(i, surface === 'c' ? tiles.rug : surface === 'm' ? tiles.metal : tiles.floor, k, a, b, d, floor ? .91 : .42)
      }
    }
    for (let col = 0; col < W; col++) {
      const delta = (col - W / 2) / F
      const dx = u - v * delta
      const dy = v + u * delta
      let a = x | 0
      let b = y | 0
      const sx = dx < 0 ? -1 : 1
      const sy = dy < 0 ? -1 : 1
      const tx = 1 / Math.abs(dx || 1e-9)
      const ty = 1 / Math.abs(dy || 1e-9)
      let mx = (dx < 0 ? x - a : a + 1 - x) * tx
      let my = (dy < 0 ? y - b : b + 1 - y) * ty
      let side, d, kind
      do {
        side = mx < my
        if (side) { d = mx; mx += tx; a += sx } else { d = my; my += ty; b += sy }
        kind = tile(s, a, b)
      } while (!tiles[kind])
      depth[col] = d
      const hitX = x + dx * d
      const hitY = y + dy * d
      const tex = kind === '#' && (a + b) % 3 === 0 ? tiles.banner : tiles[kind]
      const h = F * 2 / d
      const top = mid - h * (1 - (eye + s.jump) / 2)
      const colK = (side ? hitY : hitX) * 64 & 63
      const end = Math.min(H, Math.ceil(top + h))
      for (let j = Math.max(0, Math.floor(top)); j < end; j++) {
        const row = Math.max(0, Math.min(127, (j - top) * 128 / h | 0))
        shade((j * W + col) * 4, tex, (row * 64 + colK) * 4,
          hitX - sx * (side ? .14 : 0), hitY - sy * (side ? 0 : .14), d,
          (side ? 1 : .74) * (.48 + .55 * Math.sin(row * .021)),
          kind === 'W' ? .83 : 'XD'.includes(kind) ? .36 : 0)
      }
    }
    ctx.putImageData(frame, 0, 0)
    const objects = [...s.guards, ...s.objects.filter(o => !o.taken && 'LKB'.includes(o.kind))]
    if (s.mark && s.mark.until > s.tick) objects.push({ ...s.mark, kind: 'coin' })
    const z = o => (o.x - x) * u + (o.y - y) * v
    objects.sort((a, b) => z(b) - z(a))
    for (const o of objects) {
      const d = z(o)
      if (d < .12) continue
      const away = !o.kind && (x - o.x) * Math.cos(o.facing) + (y - o.y) * Math.sin(o.facing) < 0
      const kind = !o.kind ? away ? 'back' : 'guard' : o.kind === 'L' && !o.lit ? 'off' : o.kind
      const cx = Math.round(W / 2 + ((o.y - y) * u - (o.x - x) * v) * F / d)
      const h = Math.ceil(F * (o.kind ? 1.24 : 1.63) / d)
      const w = Math.ceil(h * .6)
      const base = Math.round(mid + (eye + s.jump) * F / d)
      const left = cx - (w >> 1)
      let start = -1
      for (let i = Math.max(0, left); i <= Math.min(W, left + w); i++) {
        if (i < W && i < left + w && depth[i] > d) {
          if (start < 0) start = i
        } else if (start >= 0) {
          ctx.save()
          ctx.beginPath()
          ctx.rect(start, 0, i - start, H)
          ctx.clip()
          ctx.drawImage(sprites[kind], left, base - h, w, h)
          if (o.lit) {
            const size = Math.round(h * (o.low ? .2 : .4))
            ctx.drawImage(flames[(Math.floor(time / 85) + Math.floor(o.x)) % 16],
              cx - (size >> 1), base - Math.round(h * .55) - size, size, size)
          }
          ctx.restore()
          start = -1
        }
      }
      if (cx < 0 || cx >= W || depth[cx] < d) continue
      if (o.lit || kind === 'K' || kind === 'B') {
        const cy = base - h * .66
        const r = w * (o.lit ? o.low ? .65 : 1.35 : .56)
        const halo = ctx.createRadialGradient(cx, cy, 0, cx, cy, r)
        halo.addColorStop(0, o.lit ? '#ff982744' : '#fff29655')
        halo.addColorStop(1, '#ff631000')
        ctx.fillStyle = halo
        ctx.fillRect(cx - r, cy - r, r * 2, r * 2)
      }
      if (!o.kind && o.target) {
        ctx.fillStyle = o.alert ? '#ff674a' : '#ffdf83'
        ctx.font = 'bold 13px monospace'
        ctx.fillText(o.alert ? '!' : '?', cx - 4, base - h - 4)
      }
    }
    hand(s)
  }
  const hand = s => {
    if (s.tick && (s.item || s.coins)) {
      ctx.drawImage(hands[s.item + Number(s.lamp)], 335,
        H - 80 + Math.round(2 * Math.sin(s.steps * Math.PI * 2)))
    }
  }
  return draw
}
