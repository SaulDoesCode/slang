// Run the emitted fallback without a browser or adapter.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdtempSync, rmSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))
const cli = join(root, 'target/release', process.platform === 'win32' ? 's3.exe' : 's3')
const source = join(root, 'examples/echo-current.s')
const dir = mkdtempSync(join(root, 'target/pixels-'))
try {
  const cpu = join(dir, 'pixels.mjs')
  execFileSync(cli, ['wgsl', '--fragment', source, '-o', join(dir, 'pixels.wgsl'), '--cpu', cpu])
  const { s3Pixel } = await import(pathToFileURL(cpu))
  for (const params of [[0, 165, 16, 0], [255.5, 21, 196, 14], [41, 219, 160, 7]]) {
    for (const y of [0, 77, 160, 196, 319]) {
      const text = execFileSync(cli, ['run', source, String(y), ...params.map(String)], { encoding: 'utf8' })
      const row = text.trim().split(/\s+/).map(Number)
      assert.equal(row.length, 420)
      for (let x = 0; x < row.length; x++) {
        assert.equal(s3Pixel(x, y, params), row[x], `Pixel (${x},${y}) with ${params}`)
      }
    }
  }
  console.log('Generated CPU shader matched 15 Slang scanlines')
} finally {
  rmSync(dir, { recursive: true, force: true })
}
