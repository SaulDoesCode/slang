import { validFinishes } from './finishes.js'
import { anchor, support } from './traversal.js'
import { kinds, validPiece, skins, maxPieces, pieceAt } from './pieces.js'
import { stairs, deck, surface, upper, loftAt, height, floorLayer } from './levels.js'
import { plan, start, solid, distance } from './world.js'

const layout = JSON.stringify([plan, start().guards.map(g => g.route)])
const cell = (x, y) => y * plan[0].length + x
const same = (o, x, y) => Math.floor(o.x) === x && Math.floor(o.y) === y
// Keep the original walkable region connected on each side of the lock.
const connected = s => {
  const closed = { ...s, open: false }
  const seen = new Set()
  const occupied = (x, y) => stairs(x, y) || solid(closed, x, y)
  for (const [x, y] of [[2, 7], [15, 2]]) {
    const queue = [[x, y]]
    for (let i = 0; i < queue.length; i++) {
      const [a, b] = queue[i]
      if (occupied(a, b) || seen.has(cell(a, b))) continue
      seen.add(cell(a, b))
      queue.push([a - 1, b], [a + 1, b], [a, b - 1], [a, b + 1])
    }
  }
  return plan.every((row, y) => [...row].every((_, x) => occupied(x, y) || seen.has(cell(x, y))))
}
const entriesClear = s => Object.keys(s.pieces).every(key => {
  const { a, b, kind } = anchor(s, +key)
  return kind === 4 || (!solid(s, a, b) && !loftAt(s, a, b) && !stairs(a, b) && !deck(a, b) &&
    !s.objects.some(o => same(o, a, b)))
})
const changed = s => {
  for (const g of s.guards) delete g.from
  s.revision++
  return true
}
const protectedTile = (x, y) => stairs(x, y) || deck(x, y) || (x === 2 && (y === 5 || y === 7)) ||
  (x === 14 && (y === 2 || y === 4))
const validLoft = (s, x, y, loft) => loft && ['.', 'L'].includes(plan[y]?.[x]) &&
  !stairs(x, y) && !deck(x, y) && !solid(s, x, y) && [240, 300].includes(loft.level) &&
  loft.level - height(y) * 100 >= 180 && skins.includes(loft.skin) && typeof loft.lamp === 'boolean'
export const edit = (s, x, y, brush, options = {}) => {
  if (!Number.isInteger(x) || !Number.isInteger(y) || !plan[y]?.[x] || s.end) return false
  const i = cell(x, y)
  const part = s.pieces[i]
  const { skin = 'oak', rise = 240, face = 0 } = options
  const loft = s.lofts[i]
  if (brush === 'lamp') {
    if (!loft) return false
    loft.lamp = !loft.lamp
    return changed(s)
  }
  if (brush === 'loft' || brush === 'cut') {
    if (s.climb || (same(s.p, x, y) && (s.p.z > height(y) || s.jump || s.velocity))) return false
    if (brush === 'cut') {
      if (!loft) return false
      delete s.lofts[i]
    } else {
      const next = { level: rise, skin, lamp: loft?.lamp || false }
      if (!validLoft(s, x, y, next)) return false
      s.lofts[i] = next
      if (!entriesClear(s)) {
        if (loft) s.lofts[i] = loft
        else delete s.lofts[i]
        return false
      }
    }
    return changed(s)
  }
  if (loft && (kinds.includes(brush) || brush === 'pillar' || brush === 'shelf')) return false
  if (brush === 'paint') {
    if (!skins.includes(skin) || !'.L#'.includes(plan[y][x]) || stairs(x, y)) return false
    if (loft && options.high) loft.skin = skin
    else if (part) part.skin = skin
    else s.paint[i] = skin
    return changed(s)
  }
  if (s.climb) return false
  const o = s.objects.find(o => same(o, x, y))
  if (brush === 'erase') {
    if (part && same(s.p, x, y)) return false
    if (part) delete s.pieces[i]
    else if (s.walls[i]) delete s.walls[i]
    else if (s.paint[i]) delete s.paint[i]
    else if (o?.kind === 'L') s.objects.splice(s.objects.indexOf(o), 1)
    else return false
    return changed(s)
  }
  if (!['.', 'L'].includes(plan[y][x])) return false
  if (kinds.includes(brush)) {
    const next = { kind: brush, rise, face, skin }
    if (!validPiece(next) || protectedTile(x, y) || s.walls[i] || o ||
        (!part && Object.keys(s.pieces).length >= maxPieces) ||
        [s.p, ...s.guards].some(p => Math.max(Math.abs(x + .5 - p.x), Math.abs(y + .5 - p.y)) < .7) ||
        s.guards.some(g => [...g.route, g.target].some(p => p && same(p, x, y)))) return false
    s.pieces[i] = next
    if (!entriesClear(s) || !connected(s)) {
      if (part) s.pieces[i] = part
      else delete s.pieces[i]
      return false
    }
    return changed(s)
  }
  if (part) return false
  if (stairs(x, y) || (x === 2 && y === 5)) return false
  if (brush === 'watch0' || brush === 'watch1') {
    if (solid(s, x, y) || (!s.open && y < 3 && x > 12)) return false
    const g = s.guards[Number(brush.at(-1))]
    const index = g.route.findIndex(p => same(p, x, y))
    if (index >= 0) {
      if (g.route.length <= 2) return false
      g.route.splice(index, 1)
    } else g.route.push({ x: x + .5, y: y + .5, z: deck(x, y) ? upper : surface(x, y, 0) })
    g.index = 0
    delete g.from
    return true
  }
  if (brush === 'pillar' || brush === 'shelf') {
    if (deck(x, y)) return false
    if (s.walls[i]) delete s.walls[i]
    else {
      const protectedCells = s.guards.flatMap(g => [...g.route, g.target].filter(Boolean))
      if (o || (x === 2 && y === 7) || (x === 14 && (y === 2 || y === 4)) ||
          protectedCells.some(p => same(p, x, y)) ||
          [s.p, ...s.guards].some(p => distance(p, { x: x + .5, y: y + .5 }) < 1)) return false
      s.walls[i] = brush === 'pillar' ? true : 'shelf'
      if (!entriesClear(s) || !connected(s)) { delete s.walls[i]; return false }
    }
    for (const g of s.guards) delete g.from
  } else if (s.walls[i]) return false
  else if (brush === 'fire') {
    if (!o) {
      s.objects.push({ kind: 'L', x: x + .5, y: y + .5, lit: true, low: false })
      if (!entriesClear(s)) { s.objects.pop(); return false }
    }
    else if (o.lit && !o.low) o.low = true
    else if (o.lit) o.lit = false
    else s.objects.splice(s.objects.indexOf(o), 1)
  } else if (['c', 's', 'm'].includes(brush)) {
    s.floor[y][x] = brush
    delete s.paint[i]
  }
  else return false
  s.revision++
  return true
}

export const snapshot = s => JSON.stringify({ version: 2, layout, state: s })
export const restore = text => {
  const { version, layout: saved, state: s } = JSON.parse(text)
  const invalid = () => { throw new Error('Invalid Gloam save') }
  if (!s || typeof s !== 'object') invalid()
  // Older v2 saves have no modular geometry.
  s.lofts ??= {}
  s.finishes ??= {}
  if (!validFinishes(s.finishes)) invalid()
  s.pieces ??= {}
  s.paint ??= {}
  s.climb ??= null
  s.vx ??= 0
  s.vy ??= 0
  if (![s.vx, s.vy].every(v => Number.isFinite(v) && Math.abs(v) <= .16)) invalid()
  for (const map of [s.pieces, s.paint]) {
    if (typeof map !== 'object' || Array.isArray(map)) invalid()
    for (const [key, value] of Object.entries(map)) {
      const i = Number(key)
      const x = i % 19
      const y = Math.floor(i / 19)
      if (!Number.isInteger(i) || String(i) !== key || !plan[y]?.[x]) invalid()
      if (map === s.paint) {
        if (!skins.includes(value)) invalid()
      } else if (!validPiece(value) || !'.L'.includes(plan[y][x]) || protectedTile(x, y) || s.walls?.[i]) invalid()
    }
  }
  if (Object.keys(s.pieces).length > maxPieces) invalid()
  const inBounds = p => p && Number.isFinite(p.x) && Number.isFinite(p.y) &&
    p.x >= 1 && p.x < 18 && p.y >= 1 && p.y < 14
  const valid = p => inBounds(p) &&
    (p.z == null || (Number.isFinite(p.z) && p.z === surface(p.x, p.y, p.z))) &&
    !solid(s, p.x, p.y)
  if (typeof s?.walls !== 'object' || !s.walls || Array.isArray(s.walls)) invalid()
  for (const [key, value] of Object.entries(s.walls)) {
    const i = Number(key)
    const x = i % 19
    const y = Math.floor(i / 19)
    if (!Number.isInteger(i) || String(i) !== key || !['.', 'L'].includes(plan[y]?.[x]) ||
        deck(x, y) || stairs(x, y) || ![true, 'shelf'].includes(value)) invalid()
  }
  if (typeof s.lofts !== 'object' || Array.isArray(s.lofts)) invalid()
  for (const [key, v] of Object.entries(s.lofts)) {
    const k = Number(key)
    if (!Number.isInteger(k) || String(k) !== key || !validLoft(s, k % 19, Math.floor(k / 19), v)) invalid()
  }
  if (version !== 2 || saved !== layout || !s || s.end || !s.walls || !Number.isSafeInteger(s.tick) ||
      !Array.isArray(s.floor) || s.floor.length !== plan.length ||
      !s.floor.every(row => Array.isArray(row) && row.length === 19 && row.every(c => ['s', 'c', 'm'].includes(c))) ||
      !(valid(s.p) || (inBounds(s.p) &&
        (pieceAt(s, s.p.x, s.p.y) || loftAt(s, s.p.x, s.p.y)) && s.p.z === support(s, s.p.x, s.p.y, s.p.z))) || !Number.isFinite(s.p.facing) || !Number.isFinite(s.p.pitch) ||
      !Array.isArray(s.guards) || s.guards.length !== 2 || !Array.isArray(s.objects)) invalid()
  if (s.jump < 0 || s.jump > 5.3 || Math.abs(s.velocity) > 1 || Math.abs(s.p.pitch) > 1.32 ||
      (s.mark && (!Number.isFinite(s.mark.until) || !Number.isFinite(s.mark.x) || !Number.isFinite(s.mark.y))) ||
      ![s.jump, s.velocity, s.steps, s.revision].every(Number.isFinite) ||
      ![0, 1].includes(s.item) || !Number.isInteger(s.coins) || s.coins < 0 || s.coins > 4 ||
      ![s.lamp, s.crouch, s.open, s.key, s.bell].every(x => typeof x === 'boolean') ||
      s.objects.length > plan.length * plan[0].length) invalid()
  const overhead = loftAt(s, s.p.x, s.p.y)
  if (overhead && floorLayer(overhead, (s.p.z ?? height(s.p.y)) + s.jump) === 2) invalid()
  for (const g of s.guards) {
    if (!Number.isInteger(g.index) || (g.from != null && !valid(g.via)) || ![g.steps, g.wait, g.alert].every(Number.isFinite) || !valid(g) || !Number.isFinite(g.facing) || !Array.isArray(g.route) || !g.route[g.index] ||
        !g.route.every(valid) || (g.target && !valid(g.target))) invalid()
  }
  if (!s.objects.every(o => o && typeof o.lit === 'boolean' && typeof o.low === 'boolean' &&
      Number.isInteger(o.x - .5) && Number.isInteger(o.y - .5) && o.x > 0 && o.x < 19 && o.y > 0 && o.y < 15 &&
      (o.kind !== 'L' || valid(o)))) invalid()
  if (new Set(s.objects.map(o => cell(o.x, o.y))).size !== s.objects.length) invalid()
  const required = start().objects.filter(o => o.kind !== 'L')
  if (!required.every(o => s.objects.some(v => v.kind === o.kind && v.x === o.x && v.y === o.y)) ||
      !s.objects.every(o => ['K', 'B', 'L', 'D', 'X'].includes(o.kind) && Number.isFinite(o.x) && Number.isFinite(o.y)) ||
      !connected(s) || !entriesClear(s)) invalid()
  if (s.climb !== null) {
    const { id, travel, down } = s.climb
    if (!Number.isInteger(id) || !s.pieces[id] || s.pieces[id].kind === 'block' ||
        !Number.isFinite(travel) || travel < 0 || travel > anchor(s, id).rise + 56 ||
        typeof down !== 'boolean' || s.crouch || s.velocity !== 0) invalid()
    const { x, y } = anchor(s, id)
    const { offset = 0, speed = 0 } = s.climb
    const rope = s.pieces[id].kind === 'rope'
    if (![offset, speed].every(Number.isFinite) || Math.abs(offset) > 1.35 || Math.abs(speed) > .14 ||
        (!rope && (offset || speed)) || distance(s.p, { x, y }) > Math.hypot(1.12, offset)) invalid()
  }
  return s
}

// Validate the whole gesture on a copy so rejected moves leave both cells intact.
export const relocate = (s, from, to, face) => {
  if (!to || !from) return
  const i = cell(from.x, from.y)
  const j = cell(to.x, to.y)
  const part = from.high ? s.lofts[i] : s.pieces[i]
  if (!part || (i !== j && (s.pieces[j] || s.lofts[j]))) return
  const next = restore(snapshot(s))
  if (!edit(next, from.x, from.y, from.high ? 'cut' : 'erase')) return
  if (!edit(next, to.x, to.y, from.high ? 'loft' : part.kind,
    { skin: part.skin, rise: part.level ?? part.rise, face: face ?? part.face })) return
  if (part.lamp) next.lofts[j].lamp = true
  return next
}
