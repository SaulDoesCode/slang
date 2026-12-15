import { height, altitude, deck, stairs, surface, upper, intersects, waypoint } from './levels.js'
export { height }
import archive from '../../../target/gloam/archive.mjs'
import { s3Pixel as suspicion } from '../../../target/gloam/alert.mjs'
const contact = [[0], [1]]
// One unit per cell. The nave runs east from the entry seal.
export const { plan } = archive
export const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y)
const point = (x, y) => ({ x: x + .5, y: y + .5 })
const watch = route => ({
  ...route[0], route, steps: 0, index: 1, facing: Math.PI, alert: 0, wait: 0, target: null
})
export const start = () => {
  const objects = []
  plan.forEach((row, y) => [...row].forEach((kind, x) => {
    if ('KBLDX'.includes(kind)) objects.push({ ...point(x, y), kind, low: false, lit: kind === 'L' })
  }))
  return {
    jump: 0, velocity: 0, revision: 0, walls: {},
    floor: plan.map((row, y) => [...row].map((_, x) => y === 7 ? 'c' : y <= 4 && x >= 13 ? 'm' : 's')),
    p: { ...point(2, 7), facing: 0, pitch: 0.09, z: 0 }, objects,
    guards: archive.patrols.map(route => watch(route.map(([x, y]) => point(x, y)))),
    tick: 0, steps: 0, item: 0, coins: 4, crouch: false, open: false,
    lamp: false, key: false, bell: false, end: '', message: '', until: 0, mark: null
  }
}
export const tile = (s, x, y) => {
  if (s.walls[Math.floor(y) * width + Math.floor(x)]) return '#'
  const c = plan[Math.floor(y)]?.[Math.floor(x)] ?? '#'
  return c === 'D' && s.open ? '.' : c
}
export const solid = (s, x, y) => '#WXD'.includes(tile(s, x, y))
export const clear = (s, a, b) => {
  const n = Math.ceil(distance(a, b) * 12)
  for (let i = 1; i < n; i++) {
    if (solid(s, a.x + (b.x - a.x) * i / n, a.y + (b.y - a.y) * i / n)) return false
  }
  return true
}
export const lightAt = (s, p) => {
  if (s.lamp) return 15
  let light = 0
  for (const o of s.objects) {
    if (!o.lit) continue
    const level = (o.low ? 8 : 18) - 5 * Math.hypot(p.x - o.x, p.y - o.y, altitude(p) - altitude(o))
    if (level > light && clear(s, p, o) && !intersects(p, o, altitude(p) + .75, altitude(o) + .85)) light = level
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
  if (intersects(listener, pos, altitude(listener) + 1, altitude(pos) + .2)) transmission *= .36
  const side = dy * Math.cos(listener.facing) - dx * Math.sin(listener.facing)
  return {
    d, transmission, pan: Math.min(1, Math.max(-1, side / Math.max(.5, d))),
    gain: transmission / (1 + .28 * d),
    cutoff: 480 + 15520 * transmission * transmission / (1 + .12 * d)
  }
}
export const emit = (s, sound, pos, name, radius, level, rate = 1) => {
  if (radius) {
    for (const g of s.guards) {
      const path = acoustic(s, pos, g)
      if (path.d <= radius * path.transmission && g.alert < 300) {
        g.target = { x: pos.x, y: pos.y, ...(pos.z ? { z: pos.z } : {}) }
        g.wait = 90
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
export const act = (s, key, sound) => {
  if (s.end) return
  if (key === 'j' && !s.jump && !s.velocity && !s.crouch) s.velocity = .127
  if (key === 'c') s.crouch = !s.crouch
  if (key === '1' || key === '2') {
    s.item = Number(key) - 1
    s.lamp = false
  }
  if (key === 'f') {
    if (s.item === 1) {
      s.lamp = !s.lamp
      emit(s, sound, s.p, 'switch', 0, .32)
    } else {
      if (!s.coins) return say(s, 'Purse empty')
      let pos = s.p
      for (let i = .1; i <= 6; i += .1) {
        const x = s.p.x + i * Math.cos(s.p.facing)
        const y = s.p.y + i * Math.sin(s.p.facing)
        if (solid(s, x, y)) break
        pos = { x, y, z: surface(x, y, altitude(s.p)) }
      }
      s.coins--
      s.mark = { x: pos.x, y: pos.y, z: pos.z, until: s.tick + 40 }
      emit(s, sound, pos, 'coin', 7, .95)
    }
  }
  if (key === 'r') {
    const o = focus(s)
    if (o?.kind === 'L') { o.low = !o.low; emit(s, sound, o, 'switch', 0, .32) }
  }
  if (key !== 'e') return
  const o = focus(s)
  if (!o) return
  switch (o.kind) {
    case 'L': o.lit = !o.lit; emit(s, sound, o, 'switch', 0, .32); break
    case 'K': s.key = o.taken = true; say(s, 'Brass key acquired'); emit(s, sound, o, 'coin', 0, .48); break
    case 'D':
      if (!s.key) return say(s, 'Find the brass key')
      s.open = o.taken = true
      emit(s, sound, o, 'door', 0, .54)
      break
    case 'B': s.bell = o.taken = true; say(s, 'Return to the western seal'); emit(s, sound, s.p, 'bell', 0, .68); break
    case 'X':
      if (!s.bell) return say(s, 'The bell is still inside')
      s.end = 'Escaped'
      emit(s, sound, s.p, 'bell', 0, .68)
  }
}

// Only search at cell boundaries or when an investigation changes destination.
const width = plan[0].length
const cell = p => Math.floor(p.y) * width + Math.floor(p.x)
const queue = new Int16Array(width * plan.length)
const parent = new Int16Array(queue.length)
const next = (s, g, dest) => {
  const a = cell(g)
  const b = cell(dest)
  if (a === b) return dest
  if (g.from === a && g.to === b && g.door === s.open) return g.via
  parent.fill(-1)
  queue[0] = parent[a] = a
  let tail = 1
  for (let i = 0; i < tail && parent[b] < 0; i++) {
    const v = queue[i]
    for (const n of [v + 1, v - 1, v + width, v - width]) {
      if (parent[n] !== -1 || stairs(n % width, Math.floor(n / width)) || solid(s, n % width, Math.floor(n / width))) continue
      parent[n] = v
      queue[tail++] = n
    }
  }
  if (parent[b] < 0) return g
  let n = b
  while (parent[n] !== a) n = parent[n]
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
  const u = Math.cos(p.facing)
  const v = Math.sin(p.facing)
  const speed = (s.crouch ? .043 : .088) / Math.max(1, Math.hypot(input.forward, input.side))
  const dx = (input.forward * u - input.side * v) * speed
  const dy = (input.forward * v + input.side * u) * speed
  const feet = altitude(p) + s.jump
  const free = (x, y) => surface(x, y, feet) <= feet + .19 &&
    !(deck(x, y) && feet > upper - 1.7 && feet < upper - .18) &&
    !(y >= 6 && y < 10 && deck(p.x, p.y) && (x < 7.1 || x > 8.9) &&
      altitude(p) === upper && feet < upper + .68) &&
    !solid(s, x - .18, y - .18) && !solid(s, x + .18, y - .18) &&
    !solid(s, x - .18, y + .18) && !solid(s, x + .18, y + .18)
  const { x, y } = p
  if (free(x + dx, y)) p.x += dx
  if (free(p.x, y + dy)) p.y += dy
  const floor = surface(p.x, p.y, feet)
  if (!s.jump && !s.velocity && feet - floor > .2) s.velocity = -.012
  p.z = floor
  if (s.velocity || s.jump) {
    const ceiling = deck(p.x, p.y) && floor < upper ? upper - .16 : 5.3
    s.jump = Math.max(0, Math.min(feet + s.velocity, ceiling - 1.62) - floor)
    s.velocity -= .012
    if (!s.jump) { s.velocity = 0; footfall(s, sound, p, 4.5) }
  }
  const offset = (lightAt(s, p) + (s.crouch && !s.jump ? 16 : 0)) * 3
  if (!s.jump) s.steps += Math.hypot(p.x - x, p.y - y)
  if (s.steps >= .94) {
    s.steps -= .94
    footfall(s, sound, p, senses[offset + 2] / 100)
  }
  for (const g of s.guards) {
    const d = Math.hypot(g.x - p.x, g.y - p.y, altitude(g) - altitude(p) - s.jump)
    const facing = (p.x - g.x) * Math.cos(g.facing) + (p.y - g.y) * Math.sin(g.facing)
    const sees = (d < .72 || (d <= senses[offset] / 100 && facing > .55 * d)) && clear(s, g, p) &&
      !intersects(g, p, altitude(g) + 1.43, altitude(p) + s.jump + (s.crouch ? .78 : 1.48))
    if (sees) {
      if (g.alert === 0) emit(s, sound, g, 'alert', 0, .95)
      g.alert = suspicion(g.alert, senses[offset + 1], contact[Number(d < .72)])
      g.target = { x: p.x, y: p.y, z: p.z }
      g.wait = 90
      if (g.alert >= 900) { s.end = 'Discovered'; return }
    } else g.alert = suspicion(g.alert, 0, contact[0])
    const dest = g.target || g.route[g.index]
    if (distance(g, dest) < .17 && Math.abs(altitude(g) - altitude(dest)) < .25) {
      if (!g.target) g.index = (g.index + 1) % g.route.length
      else if (!sees && --g.wait <= 0) g.target = null
      else if (!sees) g.facing += .06
      continue
    }
    const q = waypoint(g, dest, (actor, goal) => next(s, actor, goal))
    g.facing = Math.atan2(q.y - g.y, q.x - g.x)
    const stride = g.alert >= 300 ? .076 : g.target ? .056 : .032
    g.x += stride * Math.cos(g.facing)
    g.y += stride * Math.sin(g.facing)
    g.z = surface(g.x, g.y, altitude(g))
    g.steps += stride
    if (g.steps >= .94) {
      g.steps -= .94
      footfall(s, sound, g, 0)
    }
  }
}
