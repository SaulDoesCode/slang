import { ripples } from './ripple.js'
import court from '../../../examples/echo-court.s'
import synth from '../../../examples/echo-tone.s'
import { clock, game, tones } from './runtime.js'

const el = id => document.getElementById(id)
const canvas = document.querySelector('canvas')
const ctx = canvas.getContext('2d')
const go = el('go')
const ripple = ripples(el('renderer'))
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
const disc = (cx, cy, radius, color) => {
  ctx.beginPath()
  ctx.arc(cx, cy, radius, 0, Math.PI * 2)
  ctx.fillStyle = color
  ctx.fill()
}

// Static court markings are drawn once and reused across frames.
const ground = document.createElement('canvas')
ground.width = canvas.width
ground.height = canvas.height
const bg = ground.getContext('2d')
bg.fillStyle = '#12122b'
bg.fillRect(0, 0, 1050, 800)
bg.fillStyle = '#363355'
for (let a = 0; a <= 21; a++) {
  for (let b = 0; b <= 16; b++) bg.fillRect(x(a) - 2, y(b) - 2, 4, 4)
}
bg.strokeStyle = '#474069'
bg.lineWidth = 3
bg.strokeRect(x(0), y(0), 945, 720)
bg.beginPath()
bg.arc(525, 400, 140, 0, Math.PI * 2)
bg.stroke()
bg.fillStyle = '#494367'
for (let i = 50; i < 760; i += 30) bg.fillRect(523, i, 4, 15)

const draw = () => {
  ctx.drawImage(ground, 0, 0)
  if (duo) {
    ctx.fillStyle = '#ff966c'
    ctx.fillRect(x(21), y(view.rival) - 100, 16, 200)
  } else {
    ctx.fillStyle = '#aba2ee'
    ctx.fillRect(x(21) - 3, 40, 6, 720)
  }
  if (pulse) {
    const age = (state.tick - pulse.tick + view.alpha) / 14
    if (age < 1) ripple(ctx, x(pulse.x), y(pulse.y), age)
  }
  ctx.shadowBlur = 25
  ctx.shadowColor = ctx.fillStyle = '#82ffdd'
  ctx.fillRect(x(0) - 16, y(view.paddle) - 100, 16, 200)
  ctx.shadowColor = '#ff966c'
  disc(x(view.x), y(view.y), 16, '#ff966c')
  disc(x(view.x), y(view.y), 8, '#fff5d6')
  ctx.shadowBlur = 0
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
