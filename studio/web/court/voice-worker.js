import { Rt } from '../s.js'
import source from '../../../examples/voice.s'

self.onmessage = ({ data }) => {
  let output = ''
  const rt = new Rt({ write: s => { output += s } })
  rt.setArgv(data.map(String))
  const result = rt.runText(source)
  if (result !== 'done') throw new Error(result?.error || 'Voice stopped')
  const pcm = output.trim().split(/\s+/).map(Number)
  if (pcm.length !== 6144 || pcm.some(x => !Number.isInteger(x) || x < -32768 || x > 32767)) {
    throw new Error('Invalid sample data')
  }
  self.postMessage(Float32Array.from(pcm, x => x / 32768))
}
