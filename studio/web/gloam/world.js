import { pieceAt, index, faces } from './pieces.js'
import { anchor, grab, movePlayer, top } from './traversal.js'
import { height, altitude, onLoft, loftLight, stairs, surface, upper, intersects, waypoint } from './levels.js'
export { height }
import archive from '../../../target/gloam/archive.mjs'
import { s3Lane as suspicion } from '../../../target/gloam/alert.mjs'
import { Rt } from '../s.js'
import actions from '../../../target/gloam/actions.mjs'
import { s3Lane as jump } from '../../../target/gloam/jump.mjs'
import { s3Lane as hearing } from '../../../target/gloam/hearing.mjs'
import { s3Lane as sight } from '../../../target/gloam/sight.mjs'
import { s3Lane as watch } from '../../../target/gloam/watch.mjs'
import { s3Lane as exposure } from '../../../target/gloam/exposure.mjs'
import { s3Lane as mix } from '../../../target/gloam/mix.mjs'
import { s3Lane as path } from '../../../target/gloam/path.mjs'
import { s3Lane as shadow } from '../../../target/gloam/shadow.mjs'
// One unit per cell. The nave runs east from the entry seal.
export const { plan } = archive
export const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y)
const point = (x, y) => ({ x: x + .5, y: y + .5 })
const patrol = route => ({
  ...route[0], route, steps: 0, index: 1, facing: Math.PI, alert: 0, wait: 0, target: null
})
export const start = () => {
  const objects = []
  plan.forEach((row, y) => [...row].forEach((kind, x) => {
    if ('KBLDX'.includes(kind)) objects.push({ ...point(x, y), kind, low: false, lit: kind === 'L' })
  }))
  return {
    finishes: {}, lofts: structuredClone(archive.lofts), pieces: structuredClone(archive.course), paint: {}, climb: null, vx: 0, vy: 0,
    jump: 0, velocity: 0, revision: 0, walls: {},
    floor: plan.map((row, y) => [...row].map((_, x) => y === 7 ? 'c' : y <= 4 && x >= 13 ? 'm' : 's')),
    p: { ...point(2, 7), facing: 0, pitch: 0.09, z: 0 }, objects,
    guards: archive.patrols.map(route => patrol(route.map(([x, y]) => point(x, y)))),
    tick: 0, steps: 0, item: 0, coins: 4, crouch: false, open: false,
    lamp: false, key: false, bell: false, end: '', message: '', until: 0, mark: null
  }
}
export const tile = (s, x, y) => {
  if (s.walls[Math.floor(y) * width + Math.floor(x)]) return '#'
  const c = plan[Math.floor(y)]?.[Math.floor(x)] ?? '#'
  return c === 'D' && s.open ? '.' : c
}
export const masonry = (s, x, y) => '#WXD'.includes(tile(s, x, y))
export const solid = (s, x, y) => masonry(s, x, y) || !!pieceAt(s, x, y)
export const clear = (s, a, b, from = altitude(a) + .85, to = altitude(b) + .85) => {
  const n = Math.ceil(distance(a, b) * 12)
  for (let i = 1; i < n; i++) {
    const x = a.x + (b.x - a.x) * i / n
    const y = a.y + (b.y - a.y) * i / n
    const part = pieceAt(s, x, y)
    if (masonry(s, x, y) || (part && top(part, y) > from + (to - from) * i / n)) return false
  }
  return true
}
export const cast = (s, o, g) => {
  if (altitude(g) || altitude(o)) return null
  const d = distance(g, o)
  if (d < .05 || d >= (o.low ? 1.68 : 3.6) || !clear(s, o, g)) return null
  return { x: g.x, y: g.y, u: (g.x - o.x) / d, v: (g.y - o.y) / d, length: Math.min(160, d * 82) }
}
export const shade = (patch, x, y) => {
  const dx = (x - patch.x) * 100
  const dy = (y - patch.y) * 100
  const along = dx * patch.u + dy * patch.v
  return along < 0 ? 0 : shadow(along, dx * patch.v - dy * patch.u, patch.length)
}
export const lightAt = (s, p) => {
  if (s.lamp) return 15
  let light = onLoft(s, p) ? loftLight(s, p.x, p.y) : 0
  for (const o of s.objects) {
    if (!o.lit) continue
    let level = exposure(100 * Math.hypot(p.x - o.x, p.y - o.y, altitude(p) - altitude(o)), +o.low)
    if (level <= light || !clear(s, p, o) || intersects(p, o, altitude(p) + .75, altitude(o) + .85, s)) continue
    if (!altitude(p) && !s.jump) {
      for (const g of s.guards) {
        if (distance(g, p) > 1.65) continue
        const patch = cast(s, o, g)
        if (patch) level *= 1 - shade(patch, p.x, p.y)
      }
    }
    light = Math.max(light, level)
  }
  return Math.min(15, Math.floor(light))
}
export const focus = s => s.objects.find(o => {
  const d = distance(s.p, o)
  if (d > 1.65 || Math.abs(altitude(s.p) - altitude(o)) > 1 || o.taken) return false
  const dx = o.x - s.p.x
  const dy = o.y - s.p.y
  if (d > .48 && dx * Math.cos(s.p.facing) + dy * Math.sin(s.p.facing) < .66 * d) return false
  if ('DX'.includes(o.kind)) return true
  return clear(s, s.p, o)
})
const say = (s, msg) => { s.message = msg; s.until = s.tick + 65 }
export const material = (s, x, y) => s.floor[Math.floor(y)][Math.floor(x)]
const surfaces = { s: ['stone', 1], c: ['carpet', .42], m: ['metal', 1.45] }

// Direct path transmission is shared by the watch and the audio mixer.
// Sample each crossed obstruction once, even on a shallow diagonal.
export const acoustic = (s, pos, listener) => {
  const dx = pos.x - listener.x
  const dy = pos.y - listener.y
  const d = Math.hypot(dx, dy, altitude(pos) - altitude(listener))
  let transmission = 1
  let last = -1
  const count = Math.ceil(d * 12)
  for (let i = 1; i < count; i++) {
    const x = Math.floor(listener.x + dx * i / count)
    const y = Math.floor(listener.y + dy * i / count)
    if (last === y * width + x) continue
    last = y * width + x
    if (solid(s, x, y)) transmission *= tile(s, x, y) === 'D' ? .32 : .18
  }
  // Approximate diffraction with a single bend through a nearby open cell.
  if (transmission < 1 && d < 10) {
    const midX = Math.floor((listener.x + pos.x) / 2)
    const midY = Math.floor((listener.y + pos.y) / 2)
    for (let x = midX - 2; x <= midX + 2; x++) {
      for (let y = midY - 2; y <= midY + 2; y++) {
        if (solid(s, x, y)) continue
        const bend = point(x, y)
        const gain = .78 * d / (distance(listener, bend) + distance(bend, pos))
        if (gain > transmission && clear(s, listener, bend) && clear(s, pos, bend)) transmission = gain
      }
    }
  }
  if (intersects(listener, pos, altitude(listener) + 1, altitude(pos) + .2, s)) transmission *= .36
  const side = dy * Math.cos(listener.facing) - dx * Math.sin(listener.facing)
  return {
    d, transmission, pan: Math.min(1, Math.max(-1, side / Math.max(.5, d))),
    gain: mix(0, transmission, d),
    cutoff: mix(1, transmission, d)
  }
}
// The watch searches at the foot of a climb when the player is out of reach.
const investigate = (s, pos) => {
  if (pieceAt(s, pos.x, pos.y)) {
    const { a, b, kind } = anchor(s, index(pos.x, pos.y))
    if (kind !== 4) return { x: a, y: b }
    // Find the edge of a group of blocks, even for a perch in its center.
    const queue = [point(Math.floor(pos.x), Math.floor(pos.y))]
    const seen = new Set([index(pos.x, pos.y)])
    for (const p of queue) {
      for (const [u, v] of faces) {
        const x = p.x + u
        const y = p.y + v
        if (!solid(s, x, y) && !stairs(x, y)) return { x, y }
        const id = index(x, y)
        if (pieceAt(s, x, y) && !seen.has(id)) {
          seen.add(id)
          queue.push({ x, y })
        }
      }
    }
    return null
  }
  return { x: pos.x, y: pos.y, ...(pos.z ? { z: pos.z } : {}) }
}
export const emit = (s, sound, pos, name, radius, level, rate = 1) => {
  if (radius) {
    for (const g of s.guards) {
      const path = acoustic(s, pos, g)
      const ticks = hearing(100 * path.d, radius, path.transmission, g.alert)
      if (ticks) {
        g.target = investigate(s, pos)
        g.wait = g.target ? ticks : 0
      }
    }
  }
  const path = acoustic(s, pos, s.p)
  sound({ name, rate, ...path, gain: path.gain * level })
}
const footfall = (s, sound, actor, radius) => {
  const [name, strength] = surfaces[altitude(actor) >= upper ? 's' : material(s, actor.x, actor.y)]
  const player = actor === s.p
  const gain = player ? (s.crouch ? .085 : .29) : .63
  emit(s, sound, actor, name, radius * strength, gain * strength, player ? 1 : .78)
}
// Only command inputs run on the page machine. All durable state belongs to the game.
let response = ''
const machine = new Rt({ write: text => { response += text } })
machine.runText('{' + actions + '} perform$')
const volumes = { coin: .48, switch: .32, door: .54, bell: .68 }
export const act = (s, key, sound) => {
  if (s.end) return
  if (key === 'q' || key === 'j') {
    if (grab(s, key === 'j')) return
    if (key === 'q') return say(s, 'Stand near the marked face to climb')
  }
  if (s.climb || !['j', 'c', '1', '2', 'f', 'r', 'e'].includes(key)) return
  const o = key === 'r' || key === 'e' ? focus(s) : null
  response = ''
  machine.setArgv([key, o?.kind ?? '_', +(!s.jump && !s.velocity), +s.crouch, s.item, +s.lamp,
    s.coins, +s.key, +s.open, +s.bell].map(String))
  const result = machine.runText('perform..')
  if (result !== 'done') throw new Error(result.error || 'Action did not finish')
  const [stance, slot, lamp, coins, brass, open, bell, command, voice, ...message] = response.trim().split(/\s+/)
  Object.assign(s, { crouch: stance === '1', item: +slot, lamp: lamp === '1', coins: +coins,
    key: brass === '1', open: open === '1', bell: bell === '1' })
  if (message[0] !== 'none') say(s, message.join(' '))
  if (command === 'jump') s.velocity = .127
  if (command === 'light') o.lit = !o.lit
  if (command === 'wick') o.low = !o.low
  if (command === 'take') o.taken = true
  if (command === 'exit') s.end = 'Escaped'
  if (command === 'throw') {
    let pos = s.p
    for (let i = .1; i <= 6; i += .1) {
      const x = s.p.x + i * Math.cos(s.p.facing)
      const y = s.p.y + i * Math.sin(s.p.facing)
      if (solid(s, x, y)) break
      pos = { x, y, z: surface(x, y, altitude(s.p)) }
    }
    s.mark = { x: pos.x, y: pos.y, z: pos.z, until: s.tick + 40 }
    emit(s, sound, pos, voice, 7, .95)
  } else if (voice !== 'quiet') {
    emit(s, sound, voice === 'bell' ? s.p : o || s.p, voice, 0, volumes[voice])
  }
}

// Cache a reverse distance field per guard outside saved state.
const width = plan[0].length
const cell = p => Math.floor(p.y) * width + Math.floor(p.x)
const queue = new Int16Array(width * plan.length)
const fields = new WeakMap()
const offsets = [0, 1, -1, width, -width]
const field = (s, g, b) => {
  const old = fields.get(g)
  if (old && old.b === b && old.open === s.open && old.revision === s.revision) return old.cost
  const cost = old?.cost || new Uint16Array(queue.length)
  fields.set(g, { b, open: s.open, revision: s.revision, cost })
  cost.fill(512)
  const blocked = n => stairs(n % width, Math.floor(n / width)) || solid(s, n % width, Math.floor(n / width))
  if (blocked(b)) return cost
  queue[0] = b
  cost[b] = 0
  let tail = 1
  for (let i = 0; i < tail; i++) {
    const v = queue[i]
    for (let j = 1; j <= 4; j++) {
      const n = v + offsets[j]
      if (cost[n] !== 512 || blocked(n)) continue
      cost[n] = cost[v] + 1
      queue[tail++] = n
    }
  }
  return cost
}
const next = (s, g, dest) => {
  const a = cell(g)
  const b = cell(dest)
  if (a === b) return dest
  if (g.from === a && g.to === b && g.door === s.open) return g.via
  const cost = field(s, g, b)
  const turn = path(cost[a + 1], cost[a - 1], cost[a + width], cost[a - width])
  if (!turn) return g
  const n = a + offsets[turn]
  g.from = a
  g.to = b
  g.door = s.open
  return (g.via = point(n % width, Math.floor(n / width)))
}
export const step = (s, input, senses, sound) => {
  if (s.end) return
  s.tick++
  const p = s.p
  p.facing += input.turn * .069
  const { x, y } = p
  const climbing = !!s.climb
  movePlayer(s, input, solid, jump, radius => footfall(s, sound, p, radius),
    kind => emit(s, sound, p, kind === 'ladder' ? 'metal' : kind === 'rope' ? 'carpet' : 'stone',
      kind === 'rope' ? .8 : 2.4, .2, .86))
  const offset = (lightAt(s, p) + (s.crouch && !s.jump ? 16 : 0)) * 3
  if (!s.jump && !climbing) s.steps += Math.hypot(p.x - x, p.y - y)
  if (s.steps >= .94) {
    s.steps -= .94
    footfall(s, sound, p, senses[offset + 2] / 100 * (input.run && !s.crouch ? 1.65 : 1))
  }
  for (const g of s.guards) {
    const d = Math.hypot(g.x - p.x, g.y - p.y, altitude(g) - altitude(p) - s.jump)
    const facing = (p.x - g.x) * Math.cos(g.facing) + (p.y - g.y) * Math.sin(g.facing)
    const view = sight(d * 100, facing * 100, senses[offset])
    const eye = altitude(g) + 1.43
    const head = altitude(p) + s.jump + (s.crouch ? .78 : 1.48)
    const sees = view > 0 && clear(s, g, p, eye, head) && !intersects(g, p, eye, head, s)
    if (sees) {
      if (g.alert === 0) emit(s, sound, g, 'alert', 0, .95)
      g.alert = suspicion(g.alert, senses[offset + 1], Number(view === 2))
      g.target = investigate(s, p)
      g.wait = 90
    } else g.alert = suspicion(g.alert, 0, 0)
    const dest = g.target || g.route[g.index]
    const stride = watch(g.alert, distance(g, dest), Math.abs(altitude(g) - altitude(dest)),
      +Boolean(g.target), +sees, g.wait)
    g.walking = stride > 0
    if (stride <= 0) {
      if (!stride) { s.end = 'Discovered'; return }
      if (stride === -1) g.index = (g.index + 1) % g.route.length
      if (stride === -3) { g.wait--; g.facing += .06 }
      if (stride === -4) { g.wait = 0; g.target = null }
      continue
    }
    const q = waypoint(g, dest, (actor, goal) => next(s, actor, goal))
    if (q === g) { g.walking = false; continue }
    g.facing = Math.atan2(q.y - g.y, q.x - g.x)
    g.x += stride * Math.cos(g.facing)
    g.y += stride * Math.sin(g.facing)
    g.z = surface(g.x, g.y, altitude(g))
    g.steps += stride
    if (g.steps >= .94) {
      g.lead = !g.lead
      g.steps -= .94
      footfall(s, sound, g, 0)
    }
  }
}
