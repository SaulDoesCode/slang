import { execFileSync } from 'node:child_process'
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
execFileSync(compiler, ['wgsl', '--fragment', path('examples/gloam-fire.s'),
  '-o', path('target/gloam/fire.wgsl'), '--cpu', path('target/gloam/fire.mjs')])
const result = await build({
  define: {
    SENSES: JSON.stringify(bake('gloam-senses', 96)),
    WAVE: JSON.stringify(bake('echo-tone', 3072, '128'))
  },
  entryPoints: [fileURLToPath(new URL('play.js', here))],
  bundle: true, minify: true, write: false, format: 'iife'
})
const html = readFileSync(new URL('page.html', here), 'utf8')
writeFileSync(path('target/gloam/gloam.html'), html.replace('/* bundle */', () => result.outputFiles[0].text))
