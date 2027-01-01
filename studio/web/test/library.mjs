import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'
import { LIB } from '../std.js'
import { modules } from '../library.mjs'

const read = name => readFileSync(new URL('../../../' + name, import.meta.url), 'utf8')
assert.deepEqual(LIB, modules, 'Run node studio/web/build.mjs after editing core/std')
for (const file of ['site/machine.js', 'studio/web/s-web.js', 'studio/web/s-web.min.js']) {
  const window = {}
  runInNewContext(read(file), { window, TextEncoder, TextDecoder, Date: { now: () => 1234567890123 }, performance: { now: () => 45.9 }, document: { readyState: 'loading', addEventListener() {} } })
  const { Rt, LIB } = window.S
  assert.deepEqual({ ...LIB }, modules, file)
  let output = ''
  const rt = new Rt({ lib: LIB, write: text => { output += text } })
  rt.setArgv(['a', 'b', 'c', 'd'])
  assert.equal(rt.runText(read('examples/standalone-sum.s'), 1000000), 'done', file)
  assert.equal(output, '\n 16', file)
  output = ''
  const dither = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(dither.runText('std/dither.s. 99 128 13 4 51 dither8 > 128 190 24 1 0 85 ditherrgb >', 1000000), 'done', file)
  assert.equal(output, '\n 99 102\n 85 170 0', file)
  output = ''
  const scoped = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(scoped.runText(read('examples/private.s'), 1000000), 'done', file)
  assert.equal(output, '\n inner\n count 5\n middle\n 9\n 77\n outer', file)
  for (const bad of ['⟨⟩private', '⟨argc⟩private', '⟨a a⟩private', '⟨:x⟩private', '1 x# ⟨x⟩private'])
    assert.match(new Rt({ lib: LIB }).runText(bad + ' 4 x# x~ >').error, /private/, file)
  output = ''
  const table = new Rt({ lib: { ...LIB, 'table.s': read('examples/private-module.s') }, write: text => { output += text } })
  assert.equal(table.runText('{ {outer} > } border$ {outer layout} layout@ table.s. table.heading. table.rule. border. {~layout~} >', 1000000), 'done', file)
  assert.equal(output, '\n ----------\n Name   Qty\n ----------\n ----------\n outer\n outer layout', file)
  output = ''
  const files = { ...LIB, 'table.s': read('examples/table.s'), 'bad.s': '{rule rule} exports <-! {unexpected} >' }
  const scope = new Rt({ lib: files, write: text => { output += text } })
  assert.equal(scope.runText(read('examples/scoped.s'), 1000000), 'done', file)
  const heading = '\n ----------\n Name   Qty\n ----------'
  assert.equal(output, heading + '\n outer rule\n ----------' + heading + '\n outer rule\n outer border', file)
  for (const [path, names, message] of [
    ['bad.s', 'rule', 'duplicate module name'],
    ['table.s', 'rule rule', 'duplicate module name'],
    ['table.s', 'head', 'unknown export'],
    ['table.s', 'border', 'unknown export'],
    ['table.s', '', 'empty module list'],
    ['table.s', 'rule$', 'invalid module name'],
    ['table.s.. > ', 'rule', 'invalid module name']
  ]) {
    output = ''
    const bad = new Rt({ lib: files, write: text => { output += text } })
    assert.equal(bad.runText(`std/modules.s. sentinel {${path}} {${names}} { {unexpected} > } using >!`, 1000000), 'done', file)
    assert.equal(output, '\n sentinel ' + message, file)
  }
  output = ''
  const nested = new Rt({ lib: files, write: text => { output += text } })
  assert.equal(nested.runText('std/modules.s. {table.s} {rule} {{table.s} {heading} {heading.} using rule.} using', 1000000), 'done', file)
  assert.equal(output, heading + '\n ----------', file)
  output = ''
  const rolling = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(rolling.runText('std/bytes.s. {31323334} crc32 seed@ {3536373839} seed~ crc32extend >', 1000000), 'done', file)
  assert.equal(output, '\n 3421780262', file)
  output = ''
  const tagged = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(tagged.runText('std/bytes.s. 32 1 tag15 2080 untag15 32768 0 tag15 >', 1000000), 'done', file)
  assert.equal(output, '\n 2080 32 1 tag-error', file)
  output = ''
  const creative = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(creative.runText(read('examples/creative.s'), 1000000), 'done', file)
  assert.equal(output, '\n 440 2 84000\n 0.375 1\n -1 5 2\n bcbcbc\n b28238' +
    '\n 50360a3120310a3235350ab28238' +
    '\n 524946462800000057415645666d7420100000000100020080bb000000ee02000400100064617461040000000080ff7f', file)
  output = ''
  const hinge = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(hinge.runText(read('examples/hinge.s'), 1000000), 'done', file)
  assert.equal(output, '\n 10 0 3\n 2 0 0\n 0 0 -1', file)
  output = ''
  const walk = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(walk.runText(read('examples/byte-walk.s'), 10000), 'done', file)
  assert.equal(output, '\n 3 3\n 5 3', file)
  output = ''
  assert.equal(walk.runText(String.raw`aa bb words \l words saved \lcopy cc words 0 \l=
    saved x \l/ words y \l/ {~x~} {~y~} >`, 10000), 'done', file)
  assert.equal(output, '\n aa bb cc bb', file)
  output = ''
  const search = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(search.runText(read('examples/flatsdb-search.s'), 2000000), 'done', file)
  assert.equal(output, '\n room/a 0 0\n room/a 3 0\n room/a 1 1\n room/a 0 2\n room/a 3 2\n room/a 1 3', file)
  output = ''
  const batch = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(batch.runText(read('examples/flatsdb-find.s'), 2000000), 'done', file)
  assert.equal(output, '\n room/hall 0 room/vault 5\n room/vault 5', file)
  output = ''
  const flat = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(flat.runText(read('examples/flats.s'), 1000000), 'done', file)
  assert.equal(output, '\n loot/coin loot/ring\n gold\n 3\n bell tower', file)
  output = ''
  const tree = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(tree.runText(read('examples/flatsdb.s'), 2000000), 'done', file)
  assert.equal(output, '\n 1 12\n 8200\n loot/coin gold\n loot/ring silver', file)
  output = ''
  const packed = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(packed.runText(read('examples/flatsdb-packed.s'), 2000000), 'done', file)
  assert.equal(output, '\n 1 5 8500\n 2 4 300\n 8200\n 300', file)
  output = ''
  const cubes = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(cubes.runText(read("examples/word-cubes.s"), 2000000), "done", file)
  assert.equal(output, "\n 000000010000000000080000\n ffffff020000fdffff\n ffffffff02000000fdffffff", file)
  output = ""
  const shared = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(shared.runText(read("examples/flatsdb-shared.s"), 2000000), "done", file)
  assert.equal(output, "\n 525\n 1 2\n 1781130536", file)
  output = ""
  const squared = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(squared.runText(read("examples/flatsdb-square.s"), 2000000), "done", file)
  assert.equal(output, "\n 1113\n 1 3291249441", file)
  output = ""
  const views = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(views.runText(read("examples/flatsdb-views.s"), 2000000), "done", file)
  assert.equal(output, "\n 20485\n 1 416581236", file)
  output = ""
  const segments = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(segments.runText(read('examples/flatsdb-segments.s'), 2000000), 'done', file)
  assert.equal(output, '\n 3072\n ' + 0x59c60b6f, file)
  output = ''
  const gem = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(gem.runText(read('examples/flatsdb-gem.s'), 2000000), 'done', file)
  assert.equal(output, '\n 3 door 3 coin 3 ring\n 24 door 51 coin 51 ring\n 3 coin 3 ring\n 3 door 3 coin 3 ring', file)
  output = ''
  const money = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(money.runText(read('core/tests/cases/std_money.s'), 1000000), 'done', file)
  assert.equal(output, read('core/tests/cases/std_money.out'), file)
  output = ''
  const clock = new Rt({ lib: LIB, write: text => { output += text } })
  assert.equal(clock.runText('std/time.s. unixnow unixms monoms processid > utcnow >', 1000000), 'done', file)
  assert.equal(output, '\n 1234567890 1234567890123 45 0\n 2009-02-13T23:31:30Z', file)
  for (const n of [0, 1, 2, 3, 4, 17]) {
    output = ''
    const choice = new Rt({ lib: LIB, write: text => { output += text } })
    choice.setArgv(Array(n).fill('x'))
    assert.equal(choice.runText(read('examples/standalone-choice.s'), 1000000), 'done', file)
    const score = n * n - 7
    assert.equal(output, '\n ' + (score >= 2 ? score * 3 : score + 3), file)
    const total = n * (n - 4)
    const peak = n ? 2 * n - 5 : 0
    for (const [name, expected] of [
      ['pair', total > peak ? total * 2 : peak + 1],
      ['fraction', score / 8],
      ['decisions', Array.from({ length: n }, (_, i) => i >= 3 ? i * 2 : i + 2)
        .reduce((a, x) => a + (x >= 8 ? x - 5 : x + 5), 0)],
      ['selector', Array.from({ length: n }, (_, i) => i >= 3 ? 6 * i : i + 5)
        .reduce((a, b) => a + b, 0) / 4],
      ['lanes', Array.from({ length: n }, (_, i) => (i - 3) / 4 + 0.125).join(' ')],
      ['dyadic', score >= 2 ? score / 16 + 0.25 : score / 8],
    ]) {
      output = ''
      const rt = new Rt({ lib: LIB, write: text => { output += text } })
      rt.setArgv(Array(n).fill('x'))
      assert.equal(rt.runText(read(`examples/standalone-${name}.s`), 1000000), 'done', file)
      assert.equal(output, '\n ' + expected, file)
    }
  }
}
console.log('Studio and site match core/std and execute the numeric pipeline')
