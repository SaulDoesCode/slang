import { decode } from './sound.js'

const { patches, clips } = VOICES
const $ = query => document.querySelector(query)
const patch = $('#patch')
const status = $('output')
const save = $('a')
const fields = [
  ['Wave', ['Triangle', 'Saw', 'Square', 'Curved']],
  ['Period', 2, 48000], ['Peak', 0, 255],
  ['Attack', 1, 6141], ['Decay', 1, 6141], ['Sustain', 0, 255],
  ['Release', 1, 6141], ['Filter', ['Dry', 'Smooth', 'Bright']], ['Tap spacing', 1, 24000]
]
const controls = fields.map(([name, min, max]) => {
  const label = document.createElement('label')
  label.textContent = name
  const field = document.createElement(max ? 'input' : 'select')
  if (max) Object.assign(field, { type: 'number', min, max, required: true })
  else min.forEach((s, i) => field.add(new Option(s, i)))
  label.append(field)
  $('section').append(label)
  return field
})
const url = URL.createObjectURL(new Blob([WORKER_JS], { type: 'text/javascript' }))
const worker = new Worker(url)
URL.revokeObjectURL(url)
let audio, samples, file
const wav = data => {
  const bytes = new ArrayBuffer(44 + data.length * 2)
  const view = new DataView(bytes)
  const marker = (offset, text) => [...text].forEach((c, i) => view.setUint8(offset + i, c.charCodeAt(0)))
  marker(0, 'RIFF')
  marker(8, 'WAVEfmt ')
  marker(36, 'data')
  view.setUint32(4, bytes.byteLength - 8, true)
  view.setUint32(16, 16, true)
  view.setUint16(20, 1, true) // integer PCM
  view.setUint16(22, 1, true) // mono
  view.setUint32(24, 48000, true)
  view.setUint32(28, 96000, true)
  view.setUint16(32, 2, true)
  view.setUint16(34, 16, true)
  view.setUint32(40, bytes.byteLength - 44, true)
  data.forEach((x, i) => view.setInt16(44 + i * 2, x * 32768, true))
  return URL.createObjectURL(new Blob([bytes], { type: 'audio/wav' }))
}
const show = data => {
  samples = data
  const ctx = $('canvas').getContext('2d')
  ctx.clearRect(0, 0, 1200, 260)
  for (const [length, y, color] of [[6144, 72, '#82ffdd'], [384, 201, '#ff956f']]) {
    ctx.fillStyle = '#34405e'
    ctx.fillRect(0, y, 1200, 1)
    for (let x = 0; x < 1200; x += 75) ctx.fillRect(x, y - 52, 1, 104)
    ctx.beginPath()
    for (let i = 0; i < length; i++) ctx.lineTo(1200 * i / length, y - data[i] * 58)
    ctx.strokeStyle = color
    ctx.lineWidth = 2
    ctx.stroke()
  }
  if (file) URL.revokeObjectURL(file)
  save.href = file = wav(data)
  save.download = patch.value + '.wav'
  save.hidden = false
  status.value = 'Full clip / first 8 ms'
}
const change = () => {
  samples = null
  save.hidden = true
  const args = controls.map(c => Number(c.value))
  const [, period, peak, attack, decay, sustain, release, , tap] = args
  $('#info').textContent = period ? (48000 / period).toFixed(1) + ' Hz' : ''
  const issue = !$('form').checkValidity() ? 'Check input ranges' :
    sustain > peak ? 'Sustain exceeds peak' : attack + decay + release > 6143 ? 'Envelope too long' :
      tap * 2 > period ? 'Spacing exceeds half a period' : ''
  status.value = issue || 'Ready to render'
  $('#play').disabled = Boolean(issue)
  $('code').textContent = issue || [patch.value, ...args, '>'].join(' ')
  $('canvas').getContext('2d').clearRect(0, 0, 1200, 260)
}
const busy = value => {
  for (const c of [patch, ...controls, $('#play')]) c.disabled = value
}
const play = () => {
  const source = audio.createBufferSource()
  source.buffer = audio.createBuffer(1, samples.length, 48000)
  source.buffer.copyToChannel(samples, 0)
  source.connect(audio.destination)
  source.start()
}
worker.onmessage = e => { busy(false); show(e.data); play() }
worker.onerror = () => { busy(false); status.value = 'Render failed' }
$('form').onsubmit = e => {
  e.preventDefault()
  audio ??= new AudioContext()
  audio.resume()
  if (samples) return play()
  busy(true)
  status.value = 'Rendering in Slang…'
  worker.postMessage(controls.map(c => Number(c.value)))
}
$('section').oninput = change
for (const name of Object.keys(patches)) patch.add(new Option(name, name))
patch.onchange = () => {
  controls.forEach((c, i) => { c.value = patches[patch.value][i] })
  change()
  show(decode(clips[patch.selectedIndex]))
}
patch.onchange()
