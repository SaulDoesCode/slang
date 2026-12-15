// Bundle the Slang programs and generated GPU and CPU ripple data for offline play.
import { execFileSync } from 'node:child_process'
import { build } from 'esbuild'
import { readFileSync, mkdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const here = new URL('./', import.meta.url)
const output = new URL('../../../target/court/', here)
mkdirSync(output, { recursive: true })
const compiler = fileURLToPath(new URL('../release/' + (process.platform === 'win32' ? 's3.exe' : 's3'), output))
const source = fileURLToPath(new URL('../../../examples/echo-ripple.s', here))
const shader = new URL('echo-ripple.wgsl', output)
execFileSync(compiler, ['wgsl', source, '-o', fileURLToPath(shader)])
const fragment = new URL('echo-current.wgsl', output)
const cpu = new URL('echo-current.mjs', output)
execFileSync(compiler, ['wgsl', '--fragment', fileURLToPath(new URL('../../../examples/echo-current.s', here)),
  '-o', fileURLToPath(fragment), '--cpu', fileURLToPath(cpu)])
const sparks = execFileSync(compiler, ['run', fileURLToPath(new URL('../../../examples/echo-sparks.s', here))],
  { encoding: 'utf8' }).trim().split(/\s+/).map(Number)
if (sparks.length !== 96 || !sparks.every(Number.isFinite)) throw new Error('Expected 24 spark records')
const tables = Array.from({ length: 14 }, (_, phase) => {
  const text = execFileSync(compiler, ['run', source, String(3 + phase * 2)], { encoding: 'utf8' })
  const row = text.trim().split(/\s+/).map(Number)
  if (row.length !== 2049 || row.some(x => !Number.isInteger(x) || x < 0 || x > 255)) {
    throw new Error('Invalid opacity table')
  }
  const first = row.findIndex(x => x !== 0)
  return [first, row.slice(first, row.findLastIndex(x => x !== 0) + 1)]
})
const result = await build({
  define: {
    SPARK_FAN: JSON.stringify(sparks),
    CURRENT_SHADER: JSON.stringify(readFileSync(fragment, 'utf8')),
    RIPPLE_SHADER: JSON.stringify(readFileSync(shader, 'utf8')),
    RIPPLE_TABLES: JSON.stringify(tables)
  },
  entryPoints: [fileURLToPath(new URL('play.js', here))],
  loader: { '.s': 'text' },
  bundle: true, minify: true, write: false, format: 'iife'
})
const html = readFileSync(new URL('page.html', here), 'utf8')
writeFileSync(new URL('echo-court.html', output),
  html.replace('/* bundle */', () => result.outputFiles[0].text.replace(/<\/script/gi, '<\\/script')))
