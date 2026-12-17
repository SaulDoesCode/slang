import { altitude, intersects } from './levels.js'
import { hall } from './hall.js'
import { artwork, held } from './art.js'
import { clear, plan, cast, shade } from './world.js'

const W = 480
const H = 270
const stride = plan[0].length * 8
// Cache the strongest visible fire per eighth-tile, rebuilding on switches.
const lights = new Float32Array(stride * plan.length * 8)
const owner = new Array(lights.length)
const projected = new Float32Array(lights.length)
const project = s => {
  let active = false
  for (const o of s.objects) {
    if (!o.lit) continue
    for (const g of s.guards) {
      const patch = cast(s, o, g)
      if (!patch) continue
      if (!active) projected.set(lights)
      active = true
      const cx = Math.round(g.x * 8)
      const cy = Math.round(g.y * 8)
      for (let y = Math.max(0, cy - 14); y <= Math.min(plan.length * 8 - 1, cy + 14); y++) {
        for (let x = Math.max(0, cx - 14); x <= Math.min(stride - 1, cx + 14); x++) {
          const i = y * stride + x
          if (owner[i] === o) projected[i] *= 1 - shade(patch, x / 8, y / 8)
        }
      }
    }
  }
  return active ? projected : lights
}
const bake = s => {
  owner.fill(null)
  lights.fill(0)
  for (const o of s.objects) {
    if (!o.lit) continue
    for (let iy = -30; iy <= 30; iy++) {
      for (let ix = -30; ix <= 30; ix++) {
        const x = o.x + ix / 8
        const y = o.y + iy / 8
        const value = (o.low ? .75 : 1.6) - Math.hypot(ix, iy) / 18
        const i = (y * stride + x) * 8
        if (value > lights[i] && x > 0 && y > 0 && x < 19 && y < 15 && clear(s, o, { x, y })) {
          lights[i] = value
          owner[i] = o
        }
      }
    }
  }
}
export const renderer = canvas => {
  const ctx = canvas.getContext('2d')
  ctx.imageSmoothingEnabled = false
  const art = artwork()
  let mesh = document.getElementById('mesh')
  const backend = document.getElementById('backend')
  let shaded = false
  let render, current, previous, version, door, lamps
  const init = async cpu => {
    const target = mesh
    const fallback = e => {
      if (target !== mesh || cpu) return
      console.warn('Switching to software rendering', e)
      mesh = target.cloneNode()
      target.replaceWith(mesh)
      render = null
      init(true)
    }
    try {
      const ready = await hall(target, art, fallback, cpu)
      if (target !== mesh) return
      render = ready
      mesh.hidden = false
      backend.textContent = mesh.dataset.backend
      previous = null
      draw(current, performance.now())
    } catch (e) { fallback(e) }
  }
  const lantern = held(true, true)
  const draw = (s, time) => {
    current = s
    if (!render) return
    const key = s.objects.map(o => o.lit ? o.low ? 2 : 1 : 0).join('')
    const dirty = s !== previous || s.revision !== version || s.open !== door || key !== lamps
    if (dirty) {
      bake(s)
      previous = s
      version = s.revision
      door = s.open
      lamps = key
    }
    const flicker = 1 + .035 * Math.sin(time * .013) + .022 * Math.sin(time * .021)
    const eye = (s.crouch ? .74 : 1.36) + .018 * Math.sin(s.steps * Math.PI * 2)
    const field = project(s)
    render(s, time, field, dirty || shaded || field !== lights, eye, flicker, key)
    shaded = field !== lights
    ctx.clearRect(0, 0, W, H)
    const p = s.p
    const z = altitude(p) + s.jump + eye
    const u = Math.cos(p.facing)
    const v = Math.sin(p.facing)
    const cp = Math.cos(p.pitch)
    const sp = Math.sin(p.pitch)
    for (const o of s.objects) {
      if (!o.lit) continue
      const dx = o.x - p.x
      const dy = o.y - p.y
      const top = altitude(o) + (o.low ? .83 : .92)
      const forward = dx * u + dy * v
      const d = forward * cp + (top - z) * sp
      if (d < .25 || d > 9 || !clear(s, p, o) || intersects(p, o, z, top, s)) continue
      const x = W / 2 + (dy * u - dx * v) * 246 / d
      const y = H / 2 - ((top - z) * cp - forward * sp) * 246 / d
      const r = (o.low ? 97 : 226) * flicker / d
      const bloom = ctx.createRadialGradient(x, y, 0, x, y, r)
      bloom.addColorStop(0, '#ffcd6b61')
      bloom.addColorStop(.28, '#ff8b2b2c')
      bloom.addColorStop(1, '#e9511500')
      ctx.fillStyle = bloom
      ctx.fillRect(x - r, y - r, r * 2, r * 2)
    }
    if (s.lamp) ctx.drawImage(lantern, 358, H - 61, 74, 70)
  }
  init(location.hash === '#cpu')
  return draw
}
