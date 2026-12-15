import { execFileSync } from 'node:child_process'
import { bank } from '../court/bank.mjs'
import { build } from 'esbuild'
import { readFileSync, mkdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const here = new URL('./', import.meta.url)
const root = new URL('../../../', here)
const path = name => fileURLToPath(new URL(name, root))
const compiler = path('target/release/' + (process.platform === 'win32' ? 's3.exe' : 's3'))
const bake = (name, length, ...args) => {
  const row = execFileSync(compiler, ['run', path('examples/' + name + '.s'), ...args],
    { encoding: 'utf8' }).trim().split(/\s+/).map(Number)
  if (row.length !== length || !row.every(Number.isFinite)) throw new Error('Invalid ' + name)
  return row
}
mkdirSync(path('target/gloam'), { recursive: true })
const rows = execFileSync(compiler, ['run', path('examples/gloam-archive.s')], { encoding: 'utf8' })
  .trim().split('\n').map(line => line.trim())
const plan = rows.slice(0, 15)
const open = (x, y) => /^[.LKB]$/.test(plan[y]?.[x])
if (rows.length !== 17 || !open(2, 7) || plan[3][14] !== 'D' || plan[2][15] !== 'B' ||
    plan[7][0] !== 'X' || !open(14, 2) || !open(14, 4) ||
    plan.some((row, y) => !/^[#WXD.LKB]{19}$/.test(row) ||
      [...row].some((_, x) => (!x || !y || x === 18 || y === 14) && open(x, y))) ||
    [...'XDKB'].some(kind => plan.join('').split(kind).length !== 2)) throw new Error('Invalid archive')
const patrols = rows.slice(15).map(row => {
  const coords = row.split(/\s+/).map(Number)
  if (coords.length < 4 || coords.length % 2 || !coords.every(Number.isInteger)) throw new Error('Invalid route')
  const route = []
  for (let i = 0; i < coords.length; i += 2) {
    if (!open(coords[i], coords[i + 1])) throw new Error('Blocked waypoint')
    route.push(coords.slice(i, i + 2))
  }
  return route
})
const dimensions = bake('gloam-gallery', 21 * 6)
const gallery = Array.from({ length: 21 }, (_, i) => {
  const [x, y, w, d, z, deck] = dimensions.slice(i * 6, i * 6 + 6)
  return { x: x / 100, y: y / 100, w: w / 100, d: d / 100, z: z / 100, deck }
})
writeFileSync(path('target/gloam/archive.mjs'), 'export default ' + JSON.stringify({ plan, patrols, gallery }))
for (const name of ['fire', 'alert']) {
  execFileSync(compiler, ['wgsl', '--fragment', path('examples/gloam-' + name + '.s'),
    '-o', path('target/gloam/' + name + '.wgsl'), '--cpu', path('target/gloam/' + name + '.mjs')])
}
const { clips, patches } = bank(compiler, 'gloam-voices')
for (const name of ['stone', 'metal', 'carpet', 'coin', 'switch', 'alert', 'door', 'bell']) {
  if (!patches[name]) throw new Error('Missing sound ' + name)
}
const result = await build({
  define: {
    SENSES: JSON.stringify(bake('gloam-senses', 96)),
    VOICES: JSON.stringify(Object.fromEntries(Object.keys(patches).map((k, i) => [k, clips[i]])))
  },
  entryPoints: [fileURLToPath(new URL('play.js', here))],
  loader: { '.wgsl': 'text' }, bundle: true, minify: true, write: false, format: 'iife'
})
const html = readFileSync(new URL('page.html', here), 'utf8')
writeFileSync(path('target/gloam/gloam.html'), html.replace('/* bundle */', () => result.outputFiles[0].text))
