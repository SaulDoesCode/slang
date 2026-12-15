import { edit, snapshot, restore } from './rooms.js'
import { mixer } from './audio.js'
import { start, act, step, lightAt, focus, plan, solid } from './world.js'
import { renderer } from './render.js'

const $ = id => document.getElementById(id)
const draw = renderer($('view'))
const senses = SENSES
const keys = new Set()
let s = start()
let running = false
let muted = false
let audio, mix
const sound = event => { if (!muted) mix?.(event) }
const showMap = () => {
  const c = $('map').getContext('2d')
  c.clearRect(0, 0, 600, 534)
  c.font = 'bold 21px monospace'
  c.textAlign = 'center'
  plan.forEach((row, y) => [...row].forEach((k, x) => {
    c.fillStyle = solid(s, x, y) ? '#494752' : { c: '#68263e', s: '#14192a', m: '#256177' }[s.floor[y][x]]
    c.fillRect(15 + 30 * x, 14 + 30 * y, 29, 29)
  }))
  for (const o of s.objects) {
    if (o.taken) continue
    c.fillStyle = o.kind === 'L' ? o.lit ? '#d78443' : '#5b5b69' : '#ffd47b'
    c.fillText(o.kind === 'L' ? o.low ? '◦' : '●' : o.kind, 15 + o.x * 30, 36 + o.y * 30)
  }
  c.save()
  c.translate(15 + s.p.x * 30, 14 + s.p.y * 30)
  c.rotate(s.p.facing)
  c.fillStyle = '#71ffe3'
  c.beginPath()
  c.moveTo(14, 0)
  c.lineTo(-9, -9)
  c.lineTo(-9, 9)
  c.fill()
  c.restore()
  c.fillStyle = '#ffda9f'
  c.fillText('K key   D door   B bell   X exit', 300, 490)
  c.fillText('Red carpet · Blue metal · M back', 300, 519)
}
const labels = { K: 'Take key', D: 'Unlock', B: 'Take bell', X: 'Leave' }
const update = () => {
  const o = focus(s)
  const hint = o?.kind === 'L' ? (o.lit ? 'Snuff' : 'Ignite') + '   R · Wick ' + (o.low ? 'low' : 'high') : labels[o?.kind]
  $('prompt').textContent = s.until > s.tick ? s.message : hint ? 'E · ' + hint : ''
  $('task').textContent = s.bell ? 'Return west to the seal' : s.open ? 'Take the bell' :
    s.key ? 'Unlock the northeast vault' : 'Find the key · North gallery'
  const light = lightAt(s, s.p)
  $('meter').textContent = (s.crouch ? 'Crouched' : 'Standing') + '  ◈ ' + (light ? 'Light ' + light + '/15' : 'Dark')
  $('gear').textContent = s.item ? '2  Lantern · ' + (s.lamp ? 'On' : 'Off') : '1  Toss coin × ' + s.coins
  const danger = Math.max(...s.guards.map(g => g.alert))
  $('alert').textContent = danger ? 'SEEN ' + Math.ceil(danger / 9) + '%' : s.guards.some(g => g.target) ? 'SEARCHING' : ''
}
let previous = 0
let elapsed = 0
const display = () => {
  keys.clear()
  $('tools').hidden = $('map').hidden
  $('hud').hidden = !running
  $('cover').hidden = running || !$('map').hidden
  $('pause').textContent = running ? 'Pause' : s.end ? 'Retry' : 'Play'
  $('chart').textContent = $('map').hidden ? 'Map' : 'Back'
  if (!running && !s.tick && document.querySelector('h1').textContent !== 'GLOAM') {
    document.querySelector('h1').textContent = 'GLOAM'
    document.querySelector('p').textContent = 'Find the brass key. Steal the choir bell. Slip back through the western seal.'
    $('go').textContent = 'Enter archive →'
  }
  if (!running && s.tick) {
    document.querySelector('h1').textContent = s.end || 'Paused'
    document.querySelector('p').textContent = s.end === 'Discovered'
      ? 'Break sight behind stone. Crouch to quiet your steps. Toss coins to lead the watch away.'
      : s.end ? 'The choir falls silent. ' + (s.tick / 30).toFixed(1) + ' seconds. ' + s.coins + ' coins left.'
        : 'Crouch in shadow. Snuff the braziers. Use the map to plan your route.'
    $('go').textContent = s.end ? 'Try again' : 'Resume'
  }
  previous = performance.now()
  elapsed = 0
  update()
  draw(s, previous)
}
const resume = () => {
  if (!audio && window.AudioContext) {
    audio = new AudioContext()
    mix = mixer(audio, VOICES)
  }
  audio?.resume()
  if (s.end) s = start()
  $('map').hidden = true
  running = true
  display()
}
$('go').onclick = resume
$('pause').onclick = () => {
  if (!running) return resume()
  running = false
  display()
}
let wasPlaying
const slot = 'gloam.archive.1'
const note = text => { $('note').textContent = text }
$('save').onclick = () => {
  if (s.end) return note('Start a new run first')
  try {
    localStorage.setItem(slot, snapshot(s))
    note('Saved in this browser')
  } catch { note('Storage unavailable') }
}
$('load').onclick = () => {
  try {
    const data = localStorage.getItem(slot)
    if (!data) return note('No saved run')
    s = restore(data)
    showMap()
    display()
    note('Restored tick ' + s.tick)
  } catch { note('Cannot read saved run') }
}
$('brush').onchange = () => note($('brush').value ? 'Tap a tile to edit' : 'Tap to return')
$('map').onclick = e => {
  const tool = $('brush').value
  if (!tool) return $('chart').click()
  const box = $('map').getBoundingClientRect()
  const x = Math.floor(((e.clientX - box.left) * 600 / box.width - 15) / 30)
  const y = Math.floor(((e.clientY - box.top) * 534 / box.height - 14) / 30)
  if (s.end || !edit(s, x, y, tool)) return note('Protected or blocked tile')
  showMap()
  note('Edited · Save to keep')
}
$('chart').onclick = () => {
  if ($('map').hidden) {
    $('brush').value = ''
    note('Choose a tool to edit')
    wasPlaying = running
    running = false
    $('map').hidden = false
    showMap()
  } else {
    $('map').hidden = true
    running = wasPlaying
  }
  display()
}
$('audio').onclick = () => {
  muted = !muted
  $('audio').textContent = muted ? 'Sound off' : 'Sound on'
}
const press = key => {
  if (key === 'm' || (key === 'escape' && !$('map').hidden)) return $('chart').click()
  if (key === 'escape') return $('pause').click()
  if (!running) return
  keys.add(key)
  act(s, key, sound)
  if (s.end) { running = false; display() }
}
window.onkeydown = e => {
  if (!$('map').hidden && e.target === $('brush') && e.key !== 'm' && e.key !== 'Escape') return
  if (e.ctrlKey || e.metaKey || e.altKey) return
  const k = e.key.toLowerCase()
  if ([' ', 'pageup', 'pagedown', 'arrowup', 'arrowdown', 'arrowright', 'arrowleft'].includes(k)) e.preventDefault()
  if (!e.repeat) press(k)
}
window.onkeyup = e => keys.delete(e.key.toLowerCase())
window.onblur = () => { if (running) $('pause').click() }
for (const b of document.querySelectorAll('[data-key]')) {
  b.onpointerdown = e => {
    b.setPointerCapture(e.pointerId)
    press(b.dataset.key)
  }
  b.onlostpointercapture = () => keys.delete(b.dataset.key)
}
const tilt = delta => { s.p.pitch = Math.max(-.86, Math.min(.86, s.p.pitch + delta)) }
const view = $('view')
view.onpointerdown = e => view.setPointerCapture(e.pointerId)
view.onpointermove = e => {
  if (running && view.hasPointerCapture(e.pointerId)) {
    s.p.facing += e.movementX * 4 / view.clientWidth
    tilt(-e.movementY * 3 / view.clientWidth)
  }
}
const loop = now => {
  if (running) {
    elapsed += Math.min(200, now - previous)
    previous = now
    if (elapsed >= 1000 / 30) {
      const input = {
        forward: (keys.has('w') || keys.has('arrowup')) - (keys.has('s') || keys.has('arrowdown')),
        side: keys.has('d') - keys.has('a'),
        turn: keys.has('arrowright') - keys.has('arrowleft')
      }
      while (elapsed >= 1000 / 30) {
        tilt((keys.has('pageup') - keys.has('pagedown')) * .036)
        step(s, input, senses, sound)
        elapsed -= 1000 / 30
      }
      if (s.end) { running = false; display() } else { draw(s, now); update() }
    }
  }
  requestAnimationFrame(loop)
}
display()
requestAnimationFrame(loop)
