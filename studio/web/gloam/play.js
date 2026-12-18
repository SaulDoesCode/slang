import { workshop } from './workshop.js'
import { grip } from './traversal.js'
import { stairs, deck, upper, onLoft } from './levels.js'
import { snapshot, restore } from './rooms.js'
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
  if (editor.scene()) return
  const c = $('map').getContext('2d')
  c.clearRect(0, 0, 600, 534)
  c.font = 'bold 21px monospace'
  c.textAlign = 'center'
  plan.forEach((row, y) => [...row].forEach((k, x) => {
    c.fillStyle = solid(s, x, y) ? '#494752' : { c: '#68263e', s: '#14192a', m: '#256177' }[s.floor[y][x]]
    c.fillRect(15 + 30 * x, 14 + 30 * y, 29, 29)
    editor.draw(c, s, x, y)
  }))
  for (let y = 5; y < 10; y++) {
    for (let x = 3; x < 9; x++) {
      if (!stairs(x, y) && !deck(x, y)) continue
      c.fillStyle = '#b2854370'
      c.fillRect(15 + 30 * x, 14 + 30 * y, 29, 29)
      if (stairs(x, y)) {
        c.fillStyle = '#f2d694'
        c.fillText('›', 30 + 30 * x, 36 + 30 * y)
      }
    }
  }
  for (const [key, kind] of Object.entries(s.walls)) {
    if (kind !== 'shelf') continue
    c.fillStyle = '#ab774c'
    c.fillText('▥', 30 + 30 * (key % 19), 36 + 30 * Math.floor(key / 19))
  }
  for (const o of s.objects) {
    if (o.taken) continue
    c.fillStyle = o.kind === 'L' ? o.lit ? '#d78443' : '#5b5b69' : '#ffd47b'
    c.fillText(o.kind === 'L' ? o.low ? '◦' : '●' : o.kind, 15 + o.x * 30, 36 + o.y * 30)
  }
  if ($('brush').value.startsWith('watch')) {
    const guard = s.guards[Number($('brush').value.at(-1))]
    c.fillStyle = '#ffa369'
    guard.route.forEach((p, i) => c.fillText(String(i + 1), 15 + p.x * 30, 36 + p.y * 30))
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
  c.font = '16px monospace'
  c.fillText('≡ ladder   ⋮ rope   ⁙ wall   ▔ ledge   ■ block   ·   meters', 300, 519)
}
const labels = { K: 'Take key', D: 'Unlock', B: 'Take bell', X: 'Leave' }
const update = () => {
  const o = focus(s)
  const hint = o?.kind === 'L' ? (o.lit ? 'Snuff' : 'Ignite') + '   R · Wick ' + (o.low ? 'low' : 'high') : labels[o?.kind]
  const nearby = grip(s)
  const controls = s.climb && s.pieces[s.climb.id].kind === 'rope' ? 'W / S · Climb   A / D · Swing   Space · Leap' : 'W / S · Climb   Q · Release   Space · Push off'
  $('prompt').textContent = s.climb ? controls
    : s.until > s.tick ? s.message : nearby ? 'Q · ' + (nearby.down ? 'Descend ' : 'Grip ') + s.pieces[nearby.id].kind
      : hint ? 'E · ' + hint : ''
  $('task').textContent = s.bell ? 'Return west to the seal' : s.open ? 'Take the bell' :
    s.key ? 'Unlock the northeast vault' : 'Find the key · North gallery'
  const light = lightAt(s, s.p)
  const stance = s.climb ? 'Climbing' : s.crouch ? (s.jump ? 'Crouched · Airborne' : 'Crouched') : s.jump ? 'Airborne' : keys.has('shift') ? 'Running' : 'Standing'
  $('meter').textContent = stance + (onLoft(s, s.p) ? ' · Loft' : deck(s.p.x, s.p.y) && s.p.z === upper ? ' · Gallery' : '') + '  ◈ ' + (light ? 'Light ' + light + '/15' : 'Dark')
  $('gear').textContent = s.item ? '2  Lantern · ' + (s.lamp ? 'On' : 'Off') : '1  Toss coin × ' + s.coins
  const danger = Math.max(...s.guards.map(g => g.alert))
  $('alert').textContent = danger ? 'SEEN ' + Math.ceil(danger / 9) + '%' : s.guards.some(g => g.target) ? 'SEARCHING' : ''
}
let previous = 0
let elapsed = 0
const display = () => {
  if (!running) releaseMouse()
  keys.clear()
  $('camera').hidden = $('map').hidden
  $('coords').hidden = $('map').hidden || $('mode').textContent !== 'Plan'
  $('tools').hidden = $('files').hidden = $('map').hidden
  $('stage').classList.toggle('editing', !$('map').hidden)
  $('hud').hidden = !running
  $('cover').hidden = running || !$('map').hidden
  $('pause').textContent = running ? 'Pause' : s.end ? 'Retry' : 'Play'
  $('chart').textContent = editor.testing() ? 'End test · M' : $('map').hidden ? '3D Editor' : 'Back'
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
  if (s.end && editor.testing()) return $('chart').click()
  if (s.end) s = start()
  $('map').hidden = true
  running = true
  display()
  enterView()
}
$('go').onclick = resume
$('pause').onclick = () => {
  if (!running) return resume()
  running = false
  display()
}
let wasPlaying
const slot = 'gloam.archive.2'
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
    editor.open(true)
    display()
    note('Restored tick ' + s.tick)
  } catch { note('Cannot read saved run') }
}
$('export').onclick = () => {
  if (s.end) return note('Start a new run first')
  const a = document.createElement('a')
  a.href = URL.createObjectURL(new Blob([snapshot(s)], { type: 'application/json' }))
  a.download = 'gloam.json'
  a.click()
  setTimeout(() => URL.revokeObjectURL(a.href), 3000)
}
$('import').onclick = () => $('file').click()
$('file').onchange = async () => {
  const file = $('file').files[0]
  if (!file) return
  $('file').value = ''
  try {
    if (file.size > 262144) throw new Error('Large save')
    const result = restore(await file.text())
    if ($('map').hidden) return
    s = result
    editor.open(true)
    display()
    note('Imported · Save to keep')
  } catch { note('Incompatible or damaged save') }
}
const editor = workshop(() => s, next => { s = next }, showMap, note, resume)
$('chart').onclick = () => {
  if ($('map').hidden) {
    note('Choose a tool to edit')
    if (!editor.testing()) wasPlaying = running
    running = false
    $('map').hidden = false
    editor.open(true)
  } else {
    $('map').hidden = true
    running = wasPlaying
  }
  display()
  if (running) enterView()
}
$('audio').onclick = () => {
  muted = !muted
  $('audio').textContent = muted ? 'Sound off' : 'Sound on'
}
const press = key => {
  if (key === 'm' || (key === 'escape' && !$('map').hidden)) return $('chart').click()
  if (key === 'escape') return pauseGame()
  if (!running) return
  keys.add(key)
  act(s, key === ' ' ? 'j' : key, sound)
  if (s.end) { running = false; display() }
}
window.onkeydown = e => {
  if (!$('map').hidden && e.key === 'r' && !e.ctrlKey && !e.metaKey && !e.altKey && !e.repeat) return editor.rotate()
  if (!$('map').hidden && (e.ctrlKey || e.metaKey) && ['z', 'y'].includes(e.key.toLowerCase())) {
    e.preventDefault()
    $(e.key.toLowerCase() === 'y' || e.shiftKey ? 'redo' : 'undo').click()
    return
  }
  if (!$('map').hidden && e.key !== 'm' && e.key !== 'Escape') return
  if (e.ctrlKey || e.metaKey || e.altKey) return
  const k = e.key.toLowerCase()
  if ([' ', 'pageup', 'pagedown', 'arrowup', 'arrowdown', 'arrowright', 'arrowleft'].includes(k)) e.preventDefault()
  if (!e.repeat) press(k)
}
window.onkeyup = e => keys.delete(e.key.toLowerCase())
const pauseGame = () => { if (running) $('pause').click() }
window.onblur = pauseGame
document.addEventListener('visibilitychange', () => { if (document.hidden) pauseGame() })
for (const b of document.querySelectorAll('[data-key]')) {
  b.onpointerdown = e => {
    b.setPointerCapture(e.pointerId)
    press(b.dataset.key)
  }
  b.onlostpointercapture = () => keys.delete(b.dataset.key)
}
const tilt = delta => { s.p.pitch = Math.max(-1.32, Math.min(1.32, s.p.pitch + delta)) }
const view = $('view')
// A pointer lock can arrive after a pause or editor transition. Only a
// lock we actually acquired during play should cause a pause on loss.
let captured = false
let acceptMotion = false
let pending = false
let lastPointer = 'mouse'
document.addEventListener('pointerdown', e => { lastPointer = e.pointerType }, true)
const locked = () => document.pointerLockElement === view
const hint = text => { $('look').textContent = text }
const releaseMouse = () => {
  captured = false
  acceptMotion = false
  if (locked()) document.exitPointerLock()
  hint('Click to look / Drag')
}
const denied = () => {
  pending = false
  if (running && !locked()) hint('Drag to look · Click to retry')
}
const capture = () => {
  if (!running || pending || locked()) return
  if (!view.requestPointerLock) return hint('Drag to look')
  pending = true
  try {
    // Older browsers signal success and failure only through document events.
    view.requestPointerLock()?.catch(denied)
  } catch { denied() }
}
const enterView = () => {
  view.focus({ preventScroll: true })
  if (lastPointer === 'mouse' && matchMedia('(min-width: 761px) and (pointer: fine)').matches) capture()
}
document.addEventListener('pointerlockerror', denied)
document.addEventListener('pointerlockchange', () => {
  pending = false
  if (locked()) {
    if (!running || document.hidden) return releaseMouse()
    captured = true
    // Ignore cursor recentering and menu motion queued during capture.
    requestAnimationFrame(() => { acceptMotion = captured && locked() })
    hint('Mouse look · Click to use')
  } else if (captured) {
    captured = false
    pauseGame()
  }
})
view.onpointerdown = e => {
  if (!running || e.button !== 0) return
  if (locked()) return press('f')
  view.setPointerCapture(e.pointerId)
  if (e.pointerType === 'mouse') capture()
}
document.onmousemove = e => {
  if (running && acceptMotion && locked()) {
    s.p.facing += e.movementX * .0026
    tilt(-e.movementY * .0026)
  }
}
view.onpointermove = e => {
  if (running && !document.pointerLockElement && view.hasPointerCapture(e.pointerId)) {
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
        run: keys.has('shift'),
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
