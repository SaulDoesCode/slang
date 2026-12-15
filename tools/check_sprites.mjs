import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { game } from '../studio/web/court/runtime.js'
import { spriteBatch } from '../studio/web/court/sprites.js'
import { bursts, fanSize, burstSlots } from '../studio/web/court/effects.js'

const source = readFileSync('examples/echo-court.s', 'utf8')
const fan = execFileSync('target/release/s3', ['run', 'examples/echo-sparks.s'], { encoding: 'utf8' })
  .trim().split(/\s+/).map(Number)
assert.equal(fan.length, fanSize * 4)
const colors = { wall: 0, hit: 1, miss: 2, right: 3 }
const particles = bursts(fan, colors)
const run = game(source, 'duo', '')
const frames = []
const rows = []
const capture = { add: (...args) => rows.push(args) }
const events = new Set()
for (let tick = 1; tick <= 600; tick++) {
  const state = run(0, 0)
  for (const name of state.events) {
    if (name === 'move' || name === 'right') continue
    events.add(name)
    particles.emit(name, state, state.x, state.y)
  }
  rows.length = 0
  particles.draw(capture, tick)
  assert.ok(rows.length <= burstSlots * fanSize)
  assert.ok(rows.flat().every(Number.isFinite))
  frames.push(rows.length)
  if (tick % 7 === 0) {
    const first = rows.slice()
    rows.length = 0
    particles.draw(capture, tick)
    assert.deepEqual(rows, first)
  }
}
assert.deepEqual([...events].sort(), ['hit', 'miss', 'wall'])
particles.clear()
for (let i = 0; i < 12; i++) particles.emit('hit', { tick: 1, dx: 1 }, 0, 0)
rows.length = 0
particles.draw(capture, 1)
assert.equal(rows.length, fanSize * burstSlots)
rows.length = 0
particles.draw(capture, 25)
assert.equal(rows.length, 0)
const batch = spriteBatch(1, null)
const sprite = () => batch.add([1, 2, 3, 4], 5, 6, 7, 8)
sprite()
assert.throws(sprite, RangeError)
batch.clear()
sprite()
assert.equal(batch.count, 1)
console.log('600 ticks, peak', Math.max(...frames), 'sparks, ring wrap and batch limits passed')
