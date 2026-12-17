import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { s3Pixel } from '../target/gloam/fire.mjs'
import { s3Lane as suspicion } from '../target/gloam/alert.mjs'
import { edit, snapshot, restore } from '../studio/web/gloam/rooms.js'
import { acoustic, emit, height, start, step, act, lightAt, clear, plan, solid } from '../studio/web/gloam/world.js'

const run = (name, ...args) => execFileSync('target/release/s3', ['run', 'examples/gloam-' + name + '.s', ...args],
  { encoding: 'utf8' }).trim().split(/\s+/).map(Number)
const senses = run('senses')
assert.equal(senses.length, 96)
for (let i = 0; i < 48; i += 3) {
  assert.ok(senses[i] > senses[i + 48] && senses[i + 1] > senses[i + 49] && senses[i + 2] > senses[i + 50])
}
for (const phase of [0, 10, 30]) {
  for (const row of [0, 12, 24, 31]) {
    const pixels = run('fire', String(row), String(phase))
    assert.deepEqual(Array.from({ length: 128 }, (_, x) => s3Pixel(x, row, [phase])), pixels)
  }
}
assert.ok(plan.every(row => row.length === 19))
for (const rise of [0, 4, 16, 38]) {
  for (const near of [0, 1]) {
    const expected = run('alert', String(rise), String(near))
    assert.deepEqual(Array.from({ length: 901 }, (_, i) => suspicion(i, rise, near)), expected)
  }
}
const door = start()
const inside = { x: 14.5, y: 2.5 }
door.p = { x: 14.5, y: 4.5, facing: 0, pitch: 0 }
const watcher = door.guards[0]
Object.assign(watcher, door.p)
const heard = []
const strike = () => emit(door, e => heard.push(e), inside, 'metal', 4, .8)
strike()
assert.equal(watcher.target, null)
door.open = true
strike()
assert.deepEqual(watcher.target, inside)
assert.ok(heard[0].gain < heard[1].gain && heard[0].cutoff < heard[1].cutoff)
assert.equal(heard[1].pan, -1)
door.p.facing = Math.PI
assert.equal(acoustic(door, inside, door.p).pan, 1)
for (const [material, name, detected] of [['s', 'stone', true], ['c', 'carpet', false], ['m', 'metal', true]]) {
  const trial = start()
  const events = []
  assert.ok(edit(trial, 2, 7, material))
  Object.assign(trial.guards[0], { x: 5, y: 7.5, facing: 0 })
  trial.steps = .93
  step(trial, { turn: 0, forward: 1, side: 0 }, senses, e => events.push(e))
  assert.equal(events[0].name, name)
  assert.equal(Boolean(trial.guards[0].target), detected)
}
const edited = start()
assert.ok(edit(edited, 5, 6, 'pillar') && solid(edited, 5, 6))
assert.ok(!edit(edited, 14, 4, 'pillar'))
assert.ok(!edit(edited, 10, 7, 'pillar'))
assert.ok(edit(edited, 5, 4, 'fire') && edit(edited, 5, 4, 'fire'))
assert.ok(edited.objects.at(-1).low)
assert.ok(edit(edited, 1, 1, 'm'))
assert.deepEqual(restore(snapshot(edited)), edited)
assert.throws(() => restore('{}'))
assert.ok(edit(edited, 5, 6, 'pillar') && !solid(edited, 5, 6))
assert.equal(height(13.5), .72)
const sound = () => {}
let s = start()
const press = k => act(s, k, sound)
const advance = (n, forward = 0, side = 0, turn = 0) => {
  for (let i = 0; i < n; i++) {
    step(s, { forward, side, turn }, senses, sound)
    for (const p of [s.p, ...s.guards]) assert.ok(!solid(s, p.x, p.y))
  }
}
press('j')
advance(6)
assert.ok(s.jump > .3)
advance(19)
assert.equal(s.jump, 0)
s = start()
s.p = { x: 14.5, y: 9.5, facing: 0 }
assert.equal(lightAt(s, { x: 15.5, y: 9.5 }), 15)
const bright = lightAt(s, s.p)
press('r')
const dim = lightAt(s, s.p)
press('e')
assert.ok(bright > dim && dim > lightAt(s, s.p))
press('2')
press('f')
assert.equal(lightAt(s, s.p), 15)
press('1')
assert.ok(!s.lamp)
s = start()
press('f')
assert.equal(s.coins, 3)
assert.ok(s.guards[0].target)
s = start()
s.p = { x: 14.5, y: 4.5, facing: -Math.PI / 2 }
press('e')
assert.ok(!s.open)
assert.ok(!clear(s, s.p, { x: 14.5, y: 2.5 }))
advance(60, 1)
assert.ok(s.p.y >= 4.18)
s = start()
press('2')
press('f')
advance(200, 1)
assert.equal(s.end, 'Discovered')
s = start()
press('c')
const move = (x, y) => {
  const dx = x - s.p.x
  const dy = y - s.p.y
  s.p.facing = Math.atan2(dy, dx)
  advance(Math.round(Math.hypot(dx, dy) / .043), 1)
  assert.ok(Math.hypot(x - s.p.x, y - s.p.y) < .03, JSON.stringify([x, y, s.p, s.tick, s.end]))
}
move(2.5, 2.5)
move(9.5, 2.5)
press('e')
assert.ok(s.key)
move(10.5, 2.5)
move(10.5, 5.5)
move(14.5, 5.5)
move(14.5, 4.5)
press('e')
assert.ok(s.open)
move(14.5, 2.5)
s.p.facing = 0
press('e')
assert.ok(s.bell)
move(14.5, 5.5)
move(14.5, 12.5)
move(7.5, 12.5)
const checkpoint = snapshot(s)
assert.deepEqual(restore(checkpoint), s)
s = restore(checkpoint)
s.p.facing = Math.PI
advance(116, 1)
assert.equal(s.end, 'Discovered')
s = restore(checkpoint)
s.p.facing = -Math.PI / 2
press('f')
move(2.5, 12.5)
move(2.5, 7.5)
move(1.5, 7.5)
press('e')
assert.equal(s.end, 'Escaped')
console.log('Gloam passed, escape at tick', s.tick)

// Walk up the Slang stair, cross the nave over a guard and drop to the south.
s = start()
s.guards = []
s.p = { x: 2.5, y: 5.5, facing: 0, pitch: 0, z: 0 }
press('c')
move(7.5, 5.5)
assert.equal(s.p.z, 2.4)
move(7.5, 7.5)
assert.equal(s.p.z, 2.4)
move(7.5, 10.5)
advance(30)
assert.equal(s.jump, 0)
assert.equal(s.p.z, .18)
s = start()
assert.ok(edit(s, 1, 2, 'shelf'))
assert.ok(!edit(s, 4, 5, 'pillar'))
assert.ok(!edit(s, 8, 7, 'pillar'))
assert.ok(edit(s, 7, 7, 'watch0'))
assert.equal(s.guards[0].route.at(-1).z, 2.4)
assert.deepEqual(restore(snapshot(s)), s)
s = start()
Object.assign(s.p, { x: 7.5, y: 7.5, z: 2.4 })
s.lamp = true
Object.assign(s.guards[0], { x: 8.5, y: 7.5, facing: Math.PI })
advance(1)
assert.equal(s.guards[0].alert, 0)
s = start()
Object.assign(s.p, { x: 1.5, y: 13.5, z: .72 })
const watcher2 = s.guards[0]
watcher2.target = { x: 8.5, y: 8.5, z: 2.4 }
watcher2.wait = 90
for (let i = 0; i < 600 && watcher2.wait === 90; i++) advance(1)
assert.equal(watcher2.z, 2.4)
assert.equal(watcher2.wait, 89)
advance(550)
assert.equal(watcher2.z, height(watcher2.y))
assert.ok(watcher2.y > 9)
console.log('Upper watch route, descent, sight, patrol edits and room restore passed')

// Exercise the generated scalar ABI, including capture order and fractional outputs.
let samples = 0
for (const [name, cases] of Object.entries({
  watch: [[.16, .24, 1, 0, 2], [.17, 0, 0, 1, 0], [.12, .25, 1, 1, 3], [0, 0, 1, 0, 1]],
  route: [0, 1, 2].flatMap(goal => [[goal, .42, .18, .18], [goal, .43, .19, .2]]),
  sight: [[110, 222], [0, 100]],
  jump: [[.127, .15, 2.24], [-.04, 0, 5.3]],
  path: [[512, 512, 512], [24, 3, 12], [3, 3, 3], [9, 10, 5]],
  exposure: [[0], [1]], hearing: [[4.5, .32, 299], [7, 1, 300]],
  mix: [[.32, 4.5]], shadow: [[9, 140], [18, 60]],
  gait: Array.from({ length: 6 }, (_, channel) => [channel])
})) {
  const { s3Lane } = await import('../target/gloam/' + name + '.mjs')
  for (const args of cases) {
    const values = run(name, ...args.map(String))
    assert.ok(values.length >= 128)
    values.forEach((expected, i) => {
      const actual = s3Lane(i, ...args)
      assert.ok(Math.abs(actual - expected) < 1e-9, [name, i, ...args, actual, expected].join(' '))
      samples++
    })
  }
}
const shadeRoom = start()
shadeRoom.objects = [{ kind: 'L', lit: true, low: false, x: 2.5, y: 7.5 }]
const spot = { x: 4, y: 7.5 }
shadeRoom.guards = []
const unshaded = lightAt(shadeRoom, spot)
shadeRoom.guards.push({ x: 3.5, y: 7.5 })
assert.ok(lightAt(shadeRoom, spot) < unshaded)
shadeRoom.guards[0].z = 2.4
assert.equal(lightAt(shadeRoom, spot), unshaded)
console.log(samples, 'Slang interpreter samples matched compiled simulation')

const first = start()
const second = start()
act(first, '2', sound)
act(second, 'f', sound)
act(first, 'f', sound)
assert.deepEqual([first.lamp, first.coins, second.lamp, second.coins], [true, 4, false, 3])
act(second, 'c', sound)
act(second, 'j', sound)
assert.equal(second.velocity, 0)
assert.equal(first.crouch, false)
