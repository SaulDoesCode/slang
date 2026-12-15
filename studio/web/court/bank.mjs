import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

export const bank = (compiler, program = 'echo-voices') => {
  const run = (name, ...args) => execFileSync(compiler, ['run',
    fileURLToPath(new URL('../../../examples/' + name + '.s', import.meta.url)), ...args],
  { encoding: 'utf8' }).trim()
  const clips = []
  const routes = []
  const patches = {}
  for (const line of run(program).split('\n')) {
    const [name, ...args] = line.trim().split(/\s+/)
    const row = args.map(Number)
    if (!row.every(Number.isSafeInteger)) throw new Error('Noninteger patch or route')
    if (name === 'route') {
      routes.push(row)
      continue
    }
    const [wave, period, peak, attack, decay, sustain, release, mode, tap] = row
    if (!/^[a-zA-Z][a-zA-Z0-9]*$/.test(name) || name in patches || row.length !== 9 || row.some(n => n < 0) ||
        wave > 3 || period < 2 || period > 48000 || peak > 255 || sustain > peak ||
        !attack || !decay || !release || attack + decay + release > 6143 ||
        mode > 2 || !tap || tap > period / 2) throw new Error('Invalid voice ' + name)
    patches[name] = row
    const samples = run('voice', ...args).split(/\s+/).map(Number)
    if (samples.length !== 6144 || samples[0] || samples.at(-1) ||
        samples.some(x => !Number.isInteger(x) || x < -32768 || x > 32767)) {
      throw new Error('Invalid PCM for ' + name)
    }
    const bytes = Buffer.alloc(samples.length * 2)
    samples.forEach((x, i) => bytes.writeInt16LE(x, i * 2))
    clips.push(bytes.toString('base64'))
  }
  if (routes.length !== (program === 'echo-voices' ? 17 : 0) || routes.some(r => r.length !== 4 || r.some(i => i < 0 || i >= clips.length))) {
    throw new Error('Invalid contact routing')
  }
  return { clips, routes, patches }
}
