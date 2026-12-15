import { spriteBatch } from './sprites.js'
import { bursts, burstSlots, fanSize } from './effects.js'
import { current } from './current.js'
import { ripples } from './ripple.js'
import court from '../../../examples/echo-court.s'
import { contact, decode } from './sound.js'
import { clock, game } from './runtime.js'

const el = id => document.getElementById(id)
const canvas = el('game')
const ctx = canvas.getContext('2d')
const go = el('go')
const ripple = ripples()
const field = el('field')
field.hidden = matchMedia('(prefers-reduced-motion: reduce)').matches
el('flow').setAttribute('aria-pressed', String(!field.hidden))
const history = new Array(8)
const held = new Set()
const { clips, routes } = CONTACT_BANK
const buffers = []
let audio, target, frame, view, start, elapsed, state, running, pulse
let duo = false
let sound = true
let audioOrigin = null

const enableAudio = () => {
  if (!sound || !window.AudioContext) return
  if (!audio) {
    audio = new AudioContext()
    for (const encoded of clips) {
      const data = decode(encoded)
      const clip = audio.createBuffer(1, data.length, 48000)
      clip.copyToChannel(data, 0)
      buffers.push(clip)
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
    if (!field.hidden) sparks.emit(name, state, x(state.x), y(state.y))
    if (sound && audio) {
      const voice = audio.createBufferSource()
      voice.buffer = buffers[contact(routes, name, state)]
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
// Render glowing shapes once into a single transparent sheet.
const atlas = document.createElement('canvas')
atlas.width = 384
atlas.height = 288
const pen = atlas.getContext('2d')
const tile = (x, y, width, height, color, padding, blur, radius) => {
  const region = [x, y, width + padding * 2, height + padding * 2]
  pen.save()
  pen.beginPath()
  pen.rect(...region)
  pen.clip()
  pen.shadowBlur = blur
  pen.shadowColor = pen.fillStyle = color
  pen.beginPath()
  pen.roundRect(x + padding, y + padding, width, height, radius)
  pen.fill()
  pen.restore()
  return region
}
const left = tile(0, 0, 16, 200, '#82ffdd', 40, 22, 6)
const right = tile(100, 0, 16, 200, '#ff966c', 40, 22, 6)
const ball = tile(200, 0, 32, 32, '#ff966c', 40, 22, 16)
pen.fillStyle = '#fff5d6'
pen.beginPath()
pen.arc(256, 56, 8, 0, Math.PI * 2)
pen.fill()
const dot = tile(320, 0, 26, 26, '#ffab83', 2, 0, 13)
const sparks = bursts(SPARK_FAN, {
  hit: tile(200, 120, 24, 5, '#91ffe1', 5, 5, 3),
  miss: tile(200, 140, 19, 6, '#ff6a78', 5, 4, 1),
  wall: tile(200, 160, 18, 4, '#b3baff', 5, 5, 2),
  right: tile(200, 180, 18, 4, '#ffca93', 5, 5, 2)
})
const batch = spriteBatch(burstSlots * fanSize + history.length + 3, atlas)
const overlay = el('sprites')
const spriteCanvas = () => {
  const layer = document.createElement('canvas')
  layer.width = canvas.width
  layer.height = canvas.height
  return layer
}
const fallback = spriteCanvas()
const pen2d = fallback.getContext('2d')
const paint = () => {
  pen2d.clearRect(0, 0, canvas.width, canvas.height)
  batch.paint(pen2d)
}
let present = paint
overlay.replaceChildren(fallback)
const flow = current(field, el('renderer'), ripple, {
  prepare: async device => {
    const layer = spriteCanvas()
    const draw = await batch.prepare(device, layer)
    return onError => {
      draw()
      present = () => {
        try { draw() } catch (error) { onError(error) }
      }
      overlay.replaceChildren(layer)
    }
  },
  restore: () => {
    present = paint
    paint()
    overlay.replaceChildren(fallback)
  }
})

const trail = () => {
  for (let i = Math.min(history.length, state.tick); i > 0; i--) {
    const prev = history[(state.tick - i) % history.length]
    const size = 1 - (i - 1 + view.alpha) / history.length
    batch.add(dot, x(prev.x), y(prev.y), 30 * size, 30 * size, 0.46 * size * size)
  }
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

// The markings stay in place. Restore only the previous ripple footprint.
let dirty
const restoreCourt = (x, y, w, h) => {
  ctx.clearRect(x, y, w, h)
  ctx.drawImage(ground, x, y, w, h, x, y, w, h)
}
const draw = () => {
  const since = pulse ? state.tick - pulse.tick : 14
  flow(state.tick, state.x, state.y, Math.max(0, 14 - since))
  if (dirty) {
    const cx = Math.floor(x(dirty.x))
    const cy = y(dirty.y)
    const x0 = Math.max(0, cx - 145)
    const y0 = Math.max(0, cy - 145)
    restoreCourt(x0, y0, Math.min(canvas.width, cx + 145) - x0, Math.min(canvas.height, cy + 145) - y0)
    dirty = null
  }
  const age = since - 1 + view.alpha
  const impact = !field.hidden && age >= 0 && age < 6 && pulse.events.includes('hit')
    ? (1 - age / 6) ** 2 : 0
  batch.clear()
  trail()
  if (!field.hidden) sparks.draw(batch, state.tick - 1 + view.alpha)
  if (pulse && age >= 0 && age < 14) {
    const cx = x(pulse.x)
    const cy = y(pulse.y)
    ripple.draw(ctx, cx, cy, age / 14)
    dirty = pulse
  }
  const kick = impact * 6
  if (duo) batch.add(right, x(21) + 8 + (pulse?.x === 21 ? kick : 0), y(view.rival), 96, 280)
  batch.add(left, x(0) - 8 - (pulse?.x === 0 ? kick : 0), y(view.paddle), 96, 280)
  batch.add(ball, x(view.x), y(view.y), 112 - 21 * impact, 112 + 21 * impact)
  present()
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
  sparks.clear()
  pulse = dirty = null
  bg.clearRect(x(21) - 3, 40, 6, 720)
  bg.fillStyle = duo ? '#adbcff55' : '#aba2ee'
  bg.fillRect(x(21) - (duo ? 1.5 : 3), 40, duo ? 3 : 6, 720)
  restoreCourt(0, 0, canvas.width, canvas.height)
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
  sparks.clear()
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
