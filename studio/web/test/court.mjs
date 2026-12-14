import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { clock, game, tones } from '../court/runtime.js'

const source = name => readFileSync(new URL('../../../examples/' + name + '.s', import.meta.url), 'utf8')
const { keys, rows, paired } = JSON.parse(readFileSync(0, 'utf8'))
const court = source('echo-court')
const duo = game(court, 'duo', '')
for (const [i, row] of paired.entries()) {
  assert.equal(duo(keys[i], keys[keys.length - 1 - i]).row, row)
}
for (const fps of [30, 60, 144]) {
  for (const delayed of [false, true]) {
    const step = game(court)
    const states = [{ x: 8, y: 0, paddle: 8 }]
    const frame = clock(states[0], i => {
      const state = step(keys[i])
      assert.equal(state.row, rows[i])
      states.push(state)
      return state
    })
    let last = 0
    let debt = false
    for (let f = 0; f <= fps * 10; f++) {
      if (delayed && f >= 2 * fps && f < 2.5 * fps) continue
      const us = Math.round(f * 1e6 / fps)
      const view = frame(us)
      assert.ok(view.ticks - last <= 8)
      last = view.ticks
      debt ||= view.pending > 0
      assert.equal(view.pending + last, Math.floor(us * 60 / 1e6))
      const t = Math.min(last, Math.max(0, us * 60 / 1e6 - 1))
      for (const key of ['x', 'y', 'paddle']) {
        const a = states[Math.floor(t)][key]
        const b = states[Math.ceil(t)][key]
        assert.ok(Math.abs(view[key] - (a + (b - a) * (t % 1))) < 1e-9)
      }
    }
    assert.equal(last, 600)
    assert.equal(debt, delayed)
  }
}
for (const [name, pcm] of tones(source('echo-tone'))) {
  assert.equal(pcm.length, 3072)
  console.log(name, ...pcm.map(s => s * 32768))
}
