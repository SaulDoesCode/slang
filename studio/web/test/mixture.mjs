import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { Rt } from '../s.js'
import { LIB } from '../std.js'

const read = path => readFileSync(new URL('../../../' + path, import.meta.url), 'utf8')
assert.equal(LIB['std/mixture.s'], read('core/std/mixture.s'))

const check = (src, expected) => {
  let output = ''
  const rt = new Rt({ lib: LIB, write: s => { output += s } })
  assert.equal(rt.runText(src, 1000000), 'done')
  assert.equal(output, expected)
  assert.equal(rt.args.length, 0)
  assert.equal(rt.frames.length, 0)
}

check(read('examples/mixture.s'), '\n 6\n 5\n 6 5\n 5.5\n 5\n 1\n 3 6 9')
check(read('examples/mixture-wave.s'), '\n 2 1 0 -1 -2 -2 2 2\n 0 1 2 1 0 1 2 1')

const words = ['decide', 'residue', 'dualize', 'difference', 'discrepancy', 'coincide']
for (let x = -64; x <= 64; x++) {
  const a = x * 2
  const b = x + 2
  const values = [x > 0 ? a : b, x > 0 ? b : a, a, b, a - b, Math.abs(a - b), Number(a === b)]
  const line = words.map(word => x + ' {shape} ' + word).join(' ')
  check('std/mixture.s. {0 gt} {2 mul} {2 add} {shape} mix ' + line + ' >', '\n ' + values.join(' '))
}
