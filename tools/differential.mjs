// Run the page machine with the CLI's output and exit conventions.
import { readFileSync } from 'node:fs'
import { Rt } from '../studio/web/s.js'
import { LIB } from '../studio/web/std.js'

const [file, ...args] = process.argv.slice(2)
const rt = new Rt({ lib: LIB, write: text => process.stdout.write(text) })
rt.setArgv(args)
const status = rt.runText(readFileSync(file, 'utf8'))
if (status?.error) {
  process.stderr.write(`\ns: ${status.error}\n`)
  process.exitCode = 1
} else {
  process.exitCode = status?.exit ?? 0
}
