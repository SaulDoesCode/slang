// One unit per cell. The nave runs east from the entry seal.
export const plan = [
  '###################',
  '#.....#.....#.....#',
  '#.........K.#..B..#',
  '#..#..#..#..##D####',
  '#..L..#..L..#.....#',
  '#.................#',
  '#...L.#..#.L#..#..#',
  'X.................W',
  '#...L.#..#.L#..#..#',
  '#..L.....L.....L..#',
  '#.....#.....#.....#',
  '#..#..#..#..#..#..#',
  '#.................#',
  '#.....#.....#.....#',
  '####W######W#######'
]
export const distance = (a, b) => Math.hypot(a.x - b.x, a.y - b.y)
const point = (x, y) => ({ x: x + .5, y: y + .5 })
const watch = route => ({
  ...route[0], route, index: 1, facing: Math.PI, alert: 0, wait: 0, target: null
})
export const start = () => {
  const objects = []
  plan.forEach((row, y) => [...row].forEach((kind, x) => {
    if ('KBLDX'.includes(kind)) objects.push({ ...point(x, y), kind, low: false, lit: kind === 'L' })
  }))
  return {
    p: { ...point(2, 7), facing: 0 }, objects, guards: [
      watch([point(10, 7), point(4, 7), point(4, 12), point(10, 12)]),
      watch([point(16, 5), point(7, 5), point(7, 2), point(10, 2), point(10, 5)])
    ],
    tick: 0, steps: 0, item: 0, coins: 4, crouch: false, open: false,
    lamp: false, key: false, bell: false, end: '', message: '', until: 0, mark: null
  }
}
export const tile = (s, x, y) => {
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
    const level = (o.low ? 8 : 18) - 5 * distance(p, o)
    if (level > light && clear(s, p, o)) light = level
  }
  return Math.min(15, Math.floor(light))
}
export const focus = s => s.objects.find(o => {
  const d = distance(s.p, o)
  if (d > 1.65 || o.taken) return false
  const dx = o.x - s.p.x
  const dy = o.y - s.p.y
  if (d > .48 && dx * Math.cos(s.p.facing) + dy * Math.sin(s.p.facing) < .66 * d) return false
  if ('DX'.includes(o.kind)) return true
  return clear(s, s.p, o)
})
const say = (s, msg) => { s.message = msg; s.until = s.tick + 65 }
const noise = (s, pos, radius) => {
  for (const g of s.guards) {
    if (distance(g, pos) <= radius && g.alert < 300) {
      g.target = { ...pos }
      g.wait = 90
    }
  }
}
export const act = (s, key, sound) => {
  if (s.end) return
  if (key === 'c') s.crouch = !s.crouch
  if (key === '1' || key === '2') {
    s.item = Number(key) - 1
    s.lamp = false
  }
  if (key === ' ') {
    if (s.item === 1) {
      s.lamp = !s.lamp
      sound('switch')
    } else {
      if (!s.coins) return say(s, 'Purse empty')
      let pos = s.p
      for (let i = .1; i <= 6; i += .1) {
        const x = s.p.x + i * Math.cos(s.p.facing)
        const y = s.p.y + i * Math.sin(s.p.facing)
        if (solid(s, x, y)) break
        pos = { x, y }
      }
      s.coins--
      s.mark = { x: pos.x, y: pos.y, until: s.tick + 40 }
      noise(s, pos, 7)
      sound('coin')
    }
  }
  if (key === 'r') {
    const o = focus(s)
    if (o?.kind === 'L') { o.low = !o.low; sound('switch') }
  }
  if (key !== 'e') return
  const o = focus(s)
  if (!o) return
  switch (o.kind) {
    case 'L': o.lit = !o.lit; sound('switch'); break
    case 'K': s.key = o.taken = true; say(s, 'Brass key acquired'); sound('coin'); break
    case 'D':
      if (!s.key) return say(s, 'Find the brass key')
      s.open = o.taken = true
      sound('door')
      break
    case 'B': s.bell = o.taken = true; say(s, 'Return to the western seal'); sound('bell'); break
    case 'X':
      if (!s.bell) return say(s, 'The bell is still inside')
      s.end = 'Escaped'
      sound('bell')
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
      if (parent[n] !== -1 || solid(s, n % width, Math.floor(n / width))) continue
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
  const free = (x, y) => !solid(s, x - .18, y - .18) && !solid(s, x + .18, y - .18) &&
    !solid(s, x - .18, y + .18) && !solid(s, x + .18, y + .18)
  const { x, y } = p
  if (free(x + dx, y)) p.x += dx
  if (free(p.x, y + dy)) p.y += dy
  const offset = (lightAt(s, p) + (s.crouch ? 16 : 0)) * 3
  s.steps += Math.hypot(p.x - x, p.y - y)
  if (s.steps >= .94) {
    s.steps -= .94
    noise(s, p, senses[offset + 2] / 100)
    sound(s.crouch ? 'soft' : 'step')
  }
  for (const g of s.guards) {
    const d = distance(g, p)
    const facing = (p.x - g.x) * Math.cos(g.facing) + (p.y - g.y) * Math.sin(g.facing)
    const sees = (d < .72 || (d <= senses[offset] / 100 && facing > .55 * d)) && clear(s, g, p)
    if (sees) {
      if (g.alert === 0) sound('alert')
      g.alert += senses[offset + 1] + (d < .72 ? 48 : 0)
      g.target = { x: p.x, y: p.y }
      g.wait = 90
      if (g.alert >= 900) { s.end = 'Discovered'; return }
    } else g.alert = Math.max(0, g.alert - 14)
    const dest = g.target || g.route[g.index]
    if (distance(g, dest) < .17) {
      if (!g.target) g.index = (g.index + 1) % g.route.length
      else if (!sees && --g.wait <= 0) g.target = null
      else if (!sees) g.facing += .06
      continue
    }
    const q = next(s, g, dest)
    g.facing = Math.atan2(q.y - g.y, q.x - g.x)
    const stride = g.alert >= 300 ? .076 : g.target ? .056 : .032
    g.x += stride * Math.cos(g.facing)
    g.y += stride * Math.sin(g.facing)
  }
}
