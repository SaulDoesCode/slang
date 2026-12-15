import { decode } from '../court/sound.js'

// Each event is short. Sample listener orientation at the instant of contact.
export const mixer = (audio, voices) => {
  const buffers = new Map()
  for (const [name, encoded] of Object.entries(voices)) {
    const data = decode(encoded)
    const buffer = audio.createBuffer(1, data.length, 48000)
    buffer.copyToChannel(data, 0)
    buffers.set(name, buffer)
  }
  return ({ name, gain, pan, cutoff, rate }, when = 0) => {
    if (gain < .002) return
    const source = audio.createBufferSource()
    source.buffer = buffers.get(name)
    source.playbackRate.value = rate
    const volume = audio.createGain()
    volume.gain.value = gain
    const filter = audio.createBiquadFilter()
    filter.type = 'lowpass'
    filter.frequency.value = cutoff
    const stereo = audio.createStereoPanner()
    stereo.pan.value = pan
    source.connect(filter).connect(volume).connect(stereo).connect(audio.destination)
    source.start(when)
  }
}
