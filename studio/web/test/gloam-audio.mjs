// Bundle an offline listener using the production propagation and playback paths.
import { execFileSync } from 'node:child_process'
import { build } from 'esbuild'
import { bank } from '../court/bank.mjs'
import { fileURLToPath } from 'node:url'

const dir = fileURLToPath(new URL('.', import.meta.url))
const { clips, patches } = bank(process.argv[2], 'gloam-voices')
const voices = Object.fromEntries(Object.keys(patches).map((name, i) => [name, clips[i]]))
const senses = execFileSync(process.argv[2], ['run', fileURLToPath(
  new URL('../../../examples/gloam-senses.s', import.meta.url))], { encoding: 'utf8' }).trim().split(/\s+/).map(Number)
const result = await build({
  define: { SENSES: JSON.stringify(senses), VOICES: JSON.stringify(voices) },
  stdin: {
    resolveDir: dir,
    contents: `
      import { start, emit, step } from '../gloam/world.js'
      import { mixer } from '../gloam/audio.js'
      import { edit } from '../gloam/rooms.js'
      window.renderDemo = async () => {
        const audio = new OfflineAudioContext(2, 48000 * 6, 48000)
        const play = mixer(audio, VOICES)
        const s = start()
        const playAt = seconds => e => play(e, seconds)
        for (const [index, material] of ['c', 's', 'm'].entries()) {
          edit(s, 2, 7, material)
          for (const time of [index, index + .4]) {
            s.steps = .93
            step(s, { turn: 0, side: 0, forward: 1 }, SENSES, playAt(time))
          }
        }
        s.p = { x: 14.5, y: 4.5, facing: -Math.PI / 2 }
        for (const time of [3, 3.45, 4, 4.45]) {
          s.open = time >= 4
          emit(s, playAt(time), { x: 14.5, y: 2.5 }, 'metal', 4, .9)
        }
        s.p = { x: 8.5, y: 7.5, facing: -Math.PI / 2 }
        for (const side of [-1, 1]) {
          emit(s, playAt(side < 0 ? 5 : 5.5), { x: 8.5 + side, y: 7.5 }, 'coin', 7, .85)
        }
        const buffer = await audio.startRendering()
        const left = buffer.getChannelData(0)
        const right = buffer.getChannelData(1)
        const pcm = new DataView(new ArrayBuffer(left.length * 4))
        for (let i = 0; i < left.length; i++) {
          pcm.setInt16(i * 4, Math.round(left[i] * 32767), true)
          pcm.setInt16(i * 4 + 2, Math.round(right[i] * 32767), true)
        }
        let raw = ''
        for (let i = 0; i < pcm.byteLength; i += 8192) {
          raw += String.fromCharCode(...new Uint8Array(pcm.buffer, i, Math.min(8192, pcm.byteLength - i)))
        }
        return btoa(raw)
      }
    `
  },
  bundle: true, write: false, format: 'iife'
})
process.stdout.write(result.outputFiles[0].text)
