import { plan, start, solid, distance } from './world.js'

const layout = JSON.stringify([plan, start().guards.map(g => g.route)])
const cell = (x, y) => y * plan[0].length + x
const same = (o, x, y) => Math.floor(o.x) === x && Math.floor(o.y) === y
// Keep the original walkable region connected on each side of the lock.
const connected = s => {
  const closed = { ...s, open: false }
  const seen = new Set()
  for (const [x, y] of [[2, 7], [15, 2]]) {
    const queue = [[x, y]]
    for (let i = 0; i < queue.length; i++) {
      const [a, b] = queue[i]
      if (solid(closed, a, b) || seen.has(cell(a, b))) continue
      seen.add(cell(a, b))
      queue.push([a - 1, b], [a + 1, b], [a, b - 1], [a, b + 1])
    }
  }
  return plan.every((row, y) => [...row].every((_, x) => solid(closed, x, y) || seen.has(cell(x, y))))
}
export const edit = (s, x, y, brush) => {
  if (!Number.isInteger(x) || !Number.isInteger(y) || !['.', 'L'].includes(plan[y]?.[x])) return false
  const i = cell(x, y)
  const o = s.objects.find(o => same(o, x, y))
  if (brush === 'pillar') {
    if (s.walls[i]) delete s.walls[i]
    else {
      const protectedCells = s.guards.flatMap(g => [...g.route, g.target].filter(Boolean))
      if (o || (x === 2 && y === 7) || (x === 14 && (y === 2 || y === 4)) ||
          protectedCells.some(p => same(p, x, y)) ||
          [s.p, ...s.guards].some(p => distance(p, { x: x + .5, y: y + .5 }) < 1)) return false
      s.walls[i] = true
      if (!connected(s)) { delete s.walls[i]; return false }
    }
    for (const g of s.guards) delete g.from
  } else if (s.walls[i]) return false
  else if (brush === 'fire') {
    if (!o) s.objects.push({ kind: 'L', x: x + .5, y: y + .5, lit: true, low: false })
    else if (o.lit && !o.low) o.low = true
    else if (o.lit) o.lit = false
    else s.objects.splice(s.objects.indexOf(o), 1)
  } else if (['c', 's', 'm'].includes(brush)) s.floor[y][x] = brush
  else return false
  s.revision++
  return true
}

export const snapshot = s => JSON.stringify({ version: 1, layout, state: s })
export const restore = text => {
  const { version, layout: saved, state: s } = JSON.parse(text)
  const invalid = () => { throw new Error('Invalid Gloam save') }
  const valid = p => p && Number.isFinite(p.x) && Number.isFinite(p.y) && !solid(s, p.x, p.y)
  if (version !== 1 || saved !== layout || !s || s.end || !s.walls || !Number.isSafeInteger(s.tick) ||
      !Array.isArray(s.floor) || s.floor.length !== plan.length ||
      !s.floor.every(row => Array.isArray(row) && row.length === 19 && row.every(c => ['s', 'c', 'm'].includes(c))) ||
      !valid(s.p) || !Number.isFinite(s.p.facing) || !Number.isFinite(s.p.pitch) ||
      !Array.isArray(s.guards) || s.guards.length !== 2 || !Array.isArray(s.objects)) invalid()
  if (![s.jump, s.velocity, s.steps, s.revision].every(Number.isFinite) ||
      ![0, 1].includes(s.item) || !Number.isInteger(s.coins) || s.coins < 0 || s.coins > 4 ||
      ![s.lamp, s.crouch, s.open, s.key, s.bell].every(x => typeof x === 'boolean') ||
      s.objects.length > plan.length * plan[0].length) invalid()
  for (const g of s.guards) {
    if (![g.steps, g.wait, g.alert].every(Number.isFinite) || !valid(g) || !Number.isFinite(g.facing) || !Array.isArray(g.route) || !g.route[g.index] ||
        !g.route.every(valid) || (g.target && !valid(g.target))) invalid()
  }
  const required = start().objects.filter(o => o.kind !== 'L')
  if (!required.every(o => s.objects.some(v => v.kind === o.kind && v.x === o.x && v.y === o.y)) ||
      !s.objects.every(o => ['K', 'B', 'L', 'D', 'X'].includes(o.kind) && Number.isFinite(o.x) && Number.isFinite(o.y)) ||
      !connected(s)) invalid()
  return s
}
