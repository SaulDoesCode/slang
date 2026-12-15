import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { bank } from '../court/bank.mjs'
import { contact, decode } from '../court/sound.js'
import { game } from '../court/runtime.js'

const { clips, routes } = bank(process.argv[2])
const { keys, expected } = JSON.parse(readFileSync(0, 'utf8'))
const court = readFileSync(new URL('../../../examples/echo-court.s', import.meta.url), 'utf8')
const events = []
for (const duo of [false, true]) {
  const step = duo ? game(court, 'duo', '') : game(court, 'arcade')
  for (const [i, key] of keys.entries()) {
    const state = step(key, keys[keys.length - 1 - i])
    for (const name of state.events) {
      if (name !== 'move' && !(duo && name === 'right')) {
        events.push([duo, state.tick, contact(routes, name, state)])
      }
    }
  }
}
assert.deepEqual(events, expected)
for (const clip of clips) console.log(...decode(clip).map(x => x * 32768))
