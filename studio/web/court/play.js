import { current } from './current.js'
import { ripples } from './ripple.js'
import court from '../../../examples/echo-court.s'
import synth from '../../../examples/echo-tone.s'
import { clock, game, tones } from './runtime.js'

const el = id => document.getElementById(id)
const canvas = el('game')
const ctx = canvas.getContext('2d')
const go = el('go')
const ripple = ripples()
const field = el('field')
const flow = current(field, el('renderer'), ripple)
field.hidden = matchMedia('(prefers-reduced-motion: reduce)').matches
el('flow').setAttribute('aria-pressed', String(!field.hidden))
const history = new Array(8)
const held = new Set()
const buffers = new Map()
let audio, target, frame, view, start, elapsed, state, running, pulse
let duo = false
let sound = true
let audioOrigin = null

const enableAudio = () => {
  if (!sound || !window.AudioContext) return
  if (!audio) {
    audio = new AudioContext()
    for (const [name, data] of tones(synth)) {
      const clip = audio.createBuffer(1, data.length, 48000)
      clip.copyToChannel(data, 0)
      buffers.set(name, clip)
    }
  }
  audioOrigin = null
  audio.resume().catch(() => { el('sound').textContent = 'Audio blocked' })
}

const movement = (up, down) => held.has(up) ? 1 : held.has(down) ? 2 : 0
const step = () => {
  const key = target != null
    ? (target < state.paddle ? 1 : target > state.paddle ? 2 : 0)
    : duo ? movement('KeyW', 'KeyS') : movement('ArrowUp', 'ArrowDown')
  history[state.tick % history.length] = state
  state = advance(key, duo ? movement('ArrowUp', 'ArrowDown') : 0)
  for (const name of state.events) {
    if (name === 'move' || (duo && name === 'right')) continue
    pulse = state
    if (sound && audio) {
      const voice = audio.createBufferSource()
      voice.buffer = buffers.get(name)
      voice.connect(audio.destination)
      // Preserve tick spacing despite display jitter. Rebase after a long stall.
      const offset = (state.tick - 1) / 60
      if (audioOrigin === null || audioOrigin + offset < audio.currentTime) {
        audioOrigin = audio.currentTime + 0.04 - offset
      }
      voice.start(audioOrigin + offset)
    }
  }
  return state
}

const x = n => 52.5 + 45 * n
const y = n => 40 + 45 * n
// Paint soft edges once, outside the animation loop.
const sprite = (width, height, color, round = false) => {
  const image = document.createElement('canvas')
  image.width = width + 80
  image.height = height + 80
  const pen = image.getContext('2d')
  pen.shadowBlur = 22
  pen.shadowColor = pen.fillStyle = color
  pen.beginPath()
  pen.roundRect(40, 40, width, height, round ? 16 : 6)
  pen.fill()
  pen.shadowBlur = 0
  if (round) {
    pen.beginPath()
    pen.arc(56, 56, 8, 0, Math.PI * 2)
    pen.fillStyle = '#fff5d6'
    pen.fill()
  }
  return image
}
const ball = sprite(32, 32, '#ff966c', true)
const left = sprite(16, 200, '#82ffdd')
const right = sprite(16, 200, '#ff966c')

const trail = () => {
  ctx.fillStyle = '#ffab83'
  for (let i = Math.min(history.length, state.tick); i > 0; i--) {
    const prev = history[(state.tick - i) % history.length]
    const size = 1 - (i - 1 + view.alpha) / history.length
    ctx.globalAlpha = 0.46 * size * size
    ctx.beginPath()
    ctx.arc(x(prev.x), y(prev.y), 13 * size, 0, Math.PI * 2)
    ctx.fill()
  }
  ctx.globalAlpha = 1
}

// Static court markings are drawn once and reused across frames.
const ground = document.createElement('canvas')
ground.width = canvas.width
ground.height = canvas.height
const bg = ground.getContext('2d')
bg.fillStyle = '#99bdff44'
for (let a = 0; a <= 21; a++) {
  for (let b = 0; b <= 16; b++) bg.fillRect(x(a) - 2, y(b) - 2, 4, 4)
}
bg.strokeStyle = '#adbcff55'
bg.lineWidth = 3
bg.strokeRect(x(0), y(0), 945, 720)
bg.beginPath()
bg.arc(525, 400, 140, 0, Math.PI * 2)
bg.stroke()
bg.fillStyle = '#bbcfff66'
for (let i = 50; i < 760; i += 30) bg.fillRect(523, i, 4, 15)

const draw = () => {
  const since = pulse ? state.tick - pulse.tick : 14
  flow(state.tick, state.x, state.y, Math.max(0, 14 - since))
  ctx.clearRect(0, 0, canvas.width, canvas.height)
  ctx.drawImage(ground, 0, 0)
  trail()
  if (duo) {
    ctx.drawImage(right, x(21) - 40, y(view.rival) - 140)
  } else {
    ctx.fillStyle = '#aba2ee'
    ctx.fillRect(x(21) - 3, 40, 6, 720)
  }
  if (pulse) {
    const age = (state.tick - pulse.tick + view.alpha) / 14
    if (age < 1) ripple.draw(ctx, x(pulse.x), y(pulse.y), age)
  }
  ctx.drawImage(left, x(0) - 56, y(view.paddle) - 140)
  ctx.drawImage(ball, x(view.x) - 56, y(view.y) - 56)
  for (const name of ['hits', 'misses']) {
    const label = String(duo && name === 'misses' ? state.returns : state[name]).padStart(2, '0')
    if (el(name).textContent !== label) el(name).textContent = label
  }
  el('status').textContent = running ? 'Tick ' + state.tick : state.tick ? 'Paused' : 'Ready'
}
let advance
const loop = now => {
  if (!running) return
  elapsed = Math.max(elapsed, Math.round((now - start) * 1000))
  view = schedule(elapsed)
  draw()
  frame = requestAnimationFrame(loop)
}
const pause = () => {
  running = false
  cancelAnimationFrame(frame)
  held.clear()
  target = null
  go.textContent = state.tick ? 'Resume' : 'Start game'
  draw()
}
let schedule
const reset = () => {
  advance = duo ? game(court, 'duo', '') : game(court, 'arcade')
  state = { tick: 0, x: 8, y: 0, paddle: 8, rival: 8, returns: 0, hits: 0, misses: 0 }
  pulse = null
  elapsed = 0
  schedule = clock(state, step)
  view = schedule(0)
  pause()
}
const toggle = () => {
  if (running) return pause()
  try {
    enableAudio()
  } catch {
    sound = false
    el('sound').textContent = 'Audio unavailable'
  }
  start = performance.now() - elapsed / 1000
  running = true
  go.textContent = 'Pause'
  frame = requestAnimationFrame(loop)
}
go.onclick = toggle
const soloHelp = el('help').textContent
el('mode').onclick = () => {
  duo = !duo
  el('mode').textContent = duo ? '2P' : '1P'
  el('mode').setAttribute('aria-pressed', String(duo))
  el('left').textContent = duo ? 'Left' : 'Hits'
  el('right').textContent = duo ? 'Right' : 'Misses'
  el('help').textContent = duo ? 'W S left · ↑ ↓ right · Space to pause' : soloHelp
  reset()
}
el('reset').onclick = reset
el('flow').onclick = () => {
  field.hidden = !field.hidden
  el('flow').setAttribute('aria-pressed', String(!field.hidden))
  draw()
}
el('sound').onclick = () => {
  sound = !sound
  el('sound').textContent = sound ? 'Sound on' : 'Sound off'
  if (running && sound) enableAudio()
}
window.onkeydown = e => {
  if (e.code === 'Space') {
    e.preventDefault()
    if (!e.repeat) toggle()
  }
  const arrows = ['ArrowUp', 'ArrowDown'].includes(e.code)
  if (arrows || (duo && ['KeyW', 'KeyS'].includes(e.code))) {
    e.preventDefault()
    if (!duo || !arrows) target = null
    held.add(e.code)
  }
}
window.onkeyup = e => held.delete(e.code)
window.onblur = pause
document.onvisibilitychange = () => { if (document.hidden) pause() }
const point = e => {
  const box = canvas.getBoundingClientRect()
  target = Math.max(2, Math.min(14, Math.round(((e.clientY - box.top) / box.height * 800 - 40) / 45)))
}
canvas.onpointerdown = e => {
  canvas.setPointerCapture(e.pointerId)
  if (!running) toggle()
  point(e)
}
canvas.onpointermove = e => { if (canvas.hasPointerCapture(e.pointerId)) point(e) }
reset()
