import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { s3Pixel } from '../target/gloam/fire.mjs'
import { s3Pixel as suspicion } from '../target/gloam/alert.mjs'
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
    assert.deepEqual(Array.from({ length: 901 }, (_, i) => suspicion(i, rise, [near])), expected)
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
assert.ok(edit(edited, 5, 5, 'pillar') && solid(edited, 5, 5))
assert.ok(!edit(edited, 14, 4, 'pillar'))
assert.ok(!edit(edited, 10, 7, 'pillar'))
assert.ok(edit(edited, 5, 4, 'fire') && edit(edited, 5, 4, 'fire'))
assert.ok(edited.objects.at(-1).low)
assert.ok(edit(edited, 1, 1, 'm'))
assert.deepEqual(restore(snapshot(edited)), edited)
assert.throws(() => restore('{}'))
assert.ok(edit(edited, 5, 5, 'pillar') && !solid(edited, 5, 5))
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
advance(15)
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
press(' ')
assert.equal(lightAt(s, s.p), 15)
press('1')
assert.ok(!s.lamp)
s = start()
press(' ')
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
press(' ')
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
press(' ')
move(2.5, 12.5)
move(2.5, 7.5)
move(1.5, 7.5)
press('e')
assert.equal(s.end, 'Escaped')
console.log('Gloam passed, escape at tick', s.tick)
