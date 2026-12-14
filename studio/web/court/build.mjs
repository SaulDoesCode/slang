// Bundle both Slang programs and the page machine for offline play.
import { build } from 'esbuild'
import { readFileSync, mkdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const here = new URL('./', import.meta.url)
const output = new URL('../../../target/court/', here)
const result = await build({
  entryPoints: [fileURLToPath(new URL('play.js', here))],
  loader: { '.s': 'text' },
  bundle: true, minify: true, write: false, format: 'iife'
})
const html = readFileSync(new URL('page.html', here), 'utf8')
mkdirSync(output, { recursive: true })
writeFileSync(new URL('echo-court.html', output),
  html.replace('/* bundle */', () => result.outputFiles[0].text.replace(/<\/script/gi, '<\\/script')))
