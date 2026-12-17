import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'
import { LIB } from '../std.js'
import { modules } from '../library.mjs'

const read = name => readFileSync(new URL('../../../' + name, import.meta.url), 'utf8')
assert.deepEqual(LIB, modules, 'Run node studio/web/build.mjs after editing core/std')
for (const file of ['site/machine.js', 'studio/web/s-web.js', 'studio/web/s-web.min.js']) {
  const window = {}
  runInNewContext(read(file), { window, document: { readyState: 'loading', addEventListener() {} } })
  const { Rt, LIB } = window.S
  assert.deepEqual({ ...LIB }, modules, file)
  let output = ''
  const rt = new Rt({ lib: LIB, write: text => { output += text } })
  rt.setArgv(['a', 'b', 'c', 'd'])
  assert.equal(rt.runText(read('examples/standalone-sum.s'), 1000000), 'done', file)
  assert.equal(output, '\n 16', file)
}
console.log('Studio and site match core/std and execute the numeric pipeline')
