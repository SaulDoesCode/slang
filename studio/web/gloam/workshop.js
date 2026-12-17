import { anchor } from './traversal.js'
import { moduleMesh } from './models.js'
import { edit, snapshot, restore } from './rooms.js'
import { finishes, skins, kinds, texture, index, pieceAt } from './pieces.js'
import { stairs, deck, height } from './levels.js'
import { solid } from './world.js'

const $ = id => document.getElementById(id)
const icons = { ladder: '≡', rope: '⋮', ledge: '▔', wall: '⁙', block: '■' }
const titles = { ladder: 'Ladder', rope: 'Rope', ledge: 'Ledge', wall: 'Climb wall',
  block: 'Block', fire: 'Brazier', paint: 'Texture', erase: 'Erase', pin: 'Test start', loft: 'Loft', lamp: 'Loft light', cut: 'Cut loft' }
const hints = {
  loft: 'Drag a floor at 2.4 or 3 m. Join a matching platform. Leave the grip side open. The striped cells have space underneath.',
  lamp: 'Tap an upper floor to toggle a hanging light. It reveals you across connected tiles at the same height.',
  cut: 'Drag to remove upper floors and lights. Ground tiles stay intact.',
  paint: 'Drag across floors, masonry or pieces. A finish changes appearance. Choose a floor tool for footstep sounds.',
  pin: 'Tap a striped tile to start upstairs. Tap again to start underneath. M returns to the draft.',
  erase: 'Remove a piece, pillar, finish or brazier. Undo restores the stroke.',
  fire: 'Tap repeatedly for high flame, low flame, extinguished or removed.',
  block: 'Stack adjacent blocks at different heights. Jump up a low step or reach a higher block from a ladder.',
  ledge: 'Face the lip and grip with Q. Jump first for higher ledges. Up to 1.8 m above your feet.',
  '': 'Choose a tool, then paint the map. Use the Tool menu for floors, furniture and guard patrols.'
}
// Draw the actual piece from the approach side, with a small angle to show depth.
const preview = (tool, skin, tiles) => {
  const ctx = $('preview').getContext('2d')
  ctx.clearRect(0, 0, 288, 280)
  const part = { kind: kinds.includes(tool) ? tool : 'block', rise: +$('rise').value, skin }
  if (!kinds.includes(tool)) part.rise = ['loft', 'lamp', 'cut'].includes(tool) ? 16 : 60
  const scale = Math.min(144, 240 / (part.rise / 100 + .65))
  const project = ([x, y, z]) => [144 + ((y - .5) * .86 - (x - .5) * .5) * scale,
    140 + ((x - .5) * .33 + (y - .5) * .19 + part.rise / 200 - z) * scale]
  const draw = (tex, a, b, c, d, n) => {
    if (n.some(v => v < 0)) return
    const [x, y] = project(a)
    const [r, t] = project(b)
    const [l, bottom] = project(d)
    ctx.save()
    ctx.transform(r - x, t - y, l - x, bottom - y, x, y)
    if (tiles[tex]) ctx.drawImage(tiles[tex], 0, 0, 1, 1)
    else {
      ctx.fillStyle = { brass: '#e9b45e', wood: '#754125', iron: '#a2a6af' }[tex]
      ctx.fillRect(0, 0, 1, 1)
    }
    ctx.fillStyle = n[1] ? '#0a122466' : n[2] ? '#fff3cb26' : '#170b1511'
    ctx.fillRect(0, 0, 1, 1)
    ctx.restore()
  }
  moduleMesh(draw, part, 0, 0, 0, 1, 0)
}
export const workshop = (state, replace, redraw, note, play) => {
  const undo = []
  const redo = []
  const brush = $('brush')
  const map = $('map')
  const tiles = {}
  let skin = 'oak'
  let pin
  let draft
  let stroke
  const buttons = () => {
    $('undo').disabled = !undo.length
    $('redo').disabled = !redo.length
    $('test').disabled = !!state().end
  }
  const choose = tool => {
    brush.value = tool
    for (const opt of $('rise').options) opt.disabled = tool === 'loft' && +opt.value < 240
    if (tool === 'loft' && +$('rise').value < 240) $('rise').value = '240'
    preview(tool, skin, tiles)
    for (const b of $('palette').children) b.classList.toggle('active', b.dataset.tool === tool)
    $('help').textContent = hints[tool] || (kinds.includes(tool)
      ? 'Arrow points to the open approach tile. Face the grip, press Q, then W to climb or S to descend.'
      : tool.startsWith('watch') ? 'Select a floor to add or remove a numbered stop.' : 'Tap a tile to change the room.')
    buttons()
    redraw()
  }
  const finish = name => {
    skin = name
    preview(brush.value, skin, tiles)
    $('finish').textContent = 'Finish · ' + finishes[name][0]
    for (const b of $('swatches').children) b.setAttribute('aria-pressed', String(b.dataset.skin === name))
  }
  for (const [tool, title] of Object.entries(titles)) {
    const b = document.createElement('button')
    b.dataset.tool = tool
    b.textContent = title
    b.onclick = () => choose(tool)
    $('palette').append(b)
  }
  for (const name of skins) {
    const b = document.createElement('button')
    b.dataset.skin = name
    b.title = finishes[name][0]
    b.setAttribute('aria-label', b.title)
    tiles[name] = texture(name)
    b.append(tiles[name])
    b.onclick = () => {
      finish(name)
      if (!kinds.includes(brush.value) && brush.value !== 'loft') choose('paint')
    }
    $('swatches').append(b)
  }
  finish(skin)
  $('rise').onchange = () => preview(brush.value, skin, tiles)
  brush.onchange = () => choose(brush.value)
  $('back').onclick = () => $('chart').click()
  const remember = text => {
    undo.push(text)
    if (undo.length > 50) undo.shift()
    redo.length = 0
    buttons()
  }
  const revert = (from, to) => {
    if (!from.length) return
    to.push(snapshot(state()))
    replace(restore(from.pop()))
    buttons()
    redraw()
    note('Draft updated')
  }
  $('undo').onclick = () => revert(undo, redo)
  $('redo').onclick = () => revert(redo, undo)
  $('shuffle').onclick = () => {
    const s = state()
    if (s.end) return
    const parts = [...Object.values(s.pieces), ...Object.values(s.lofts)]
    const keys = Object.keys(s.paint)
    const pick = old => skins[(skins.indexOf(old) + 1 + Math.floor(Math.random() * (skins.length - 1))) % skins.length]
    if (parts.length + keys.length) {
      remember(snapshot(s))
      for (const p of parts) p.skin = pick(p.skin)
      for (const i of keys) s.paint[i] = pick(s.paint[i])
      s.revision++
      note('Shuffled pieces and painted tiles')
    }
    finish(pick(skin))
    redraw()
  }
  const paint = e => {
    const box = map.getBoundingClientRect()
    const x = Math.floor(((e.clientX - box.left) * 600 / box.width - 15) / 30)
    const y = Math.floor(((e.clientY - box.top) * 534 / box.height - 14) / 30)
    if (x < 0 || x > 18 || y < 0 || y > 14) return
    const i = index(x, y)
    if (stroke.seen.has(i)) return
    stroke.seen.add(i)
    const s = state()
    const tool = brush.value
    if (tool === 'pin') {
      if (solid(s, x, y) || stairs(x, y) || deck(x, y)) return note('Choose open ground')
      const upstairs = s.lofts[i] && !(pin && index(pin.x, pin.y) === i && pin.z > height(y))
      pin = { x: x + .5, y: y + .5, z: upstairs ? s.lofts[i].level / 100 : height(y) }
      note((upstairs ? 'Loft' : 'Ground') + ' start · M ends the test')
    } else {
      const options = { skin, rise: +$('rise').value, face: +$('face').value }
      if (!edit(s, x, y, tool, options)) {
        return note(s.climb ? 'Release your grip first' : 'Blocked · Leave the arrow side clear and avoid patrol stops')
      }
      if (!stroke.saved) { remember(stroke.before); stroke.saved = true }
      if (pin && solid(s, pin.x, pin.y)) pin = null
      note('Edited · ' + x + ', ' + y + ' · Save to keep')
    }
    redraw()
  }
  map.onpointerdown = e => {
    if (!brush.value) return
    map.setPointerCapture(e.pointerId)
    stroke = { seen: new Set(), before: snapshot(state()) }
    paint(e)
  }
  map.onpointermove = e => {
    if (stroke && map.hasPointerCapture(e.pointerId) && ['paint', 'erase', 's', 'm', 'c', 'block', 'loft', 'cut'].includes(brush.value)) paint(e)
  }
  map.onlostpointercapture = () => { stroke = null }
  map.onclick = () => { if (!brush.value) $('chart').click() }
  $('test').onclick = () => {
    if (state().end) return
    draft = snapshot(state())
    const test = restore(draft)
    if (pin && !solid(test, pin.x, pin.y)) {
      const loft = test.lofts[index(pin.x, pin.y)]
      const upper = loft && pin.z > height(pin.y)
      Object.assign(test.p, pin, { z: upper ? loft.level / 100 : height(pin.y), pitch: upper ? -.25 : 0 })
      for (const key of Object.keys(test.pieces)) {
        const { a, b, u, v, kind } = anchor(test, +key)
        if (kind !== 4 && a === pin.x && b === pin.y) {
          test.p.facing = Math.atan2(-v, -u)
          test.p.pitch = .16
          test.p.x += .24 * u
          test.p.y += .24 * v
          break
        }
      }
      Object.assign(test, { climb: null, jump: 0, velocity: 0, vx: 0, vy: 0, crouch: false })
    }
    replace(test)
    play()
  }
  return {
    open (reset) {
      if (draft) {
        replace(restore(draft))
        draft = null
        note('Back to your draft')
      } else if (reset) {
        pin = null
        undo.length = redo.length = 0
      }
      choose('')
    },
    testing: () => !!draft,
    draw (c, s, x, y) {
      const i = index(x, y)
      const part = pieceAt(s, x, y)
      const name = part?.skin || s.paint[i]
      const a = 15 + x * 30
      const b = 14 + y * 30
      const loft = s.lofts[i]
      if (loft) {
        c.save()
        c.drawImage(tiles[loft.skin], a, b, 29, 29)
        c.fillStyle = '#0e183890'
        c.fillRect(a, b, 29, 29)
        c.fillStyle = '#8de1ef'
        for (let t = 0; t < 27; t += 6) c.fillRect(a + t, b, 4, 3)
        c.font = '12px monospace'
        c.fillText((loft.level / 100).toFixed(1), a + 14, b + 24)
        if (loft.lamp) {
          c.fillStyle = '#ffd980'
          c.fillText('◆', a + 14, b + 13)
        }
        c.restore()
      }
      if (!loft && name) c.drawImage(tiles[name], a, b, 29, 29)
      if (part) {
        c.save()
        c.fillStyle = '#090c16a8'
        c.fillRect(a, b, 29, 29)
        c.strokeStyle = '#e8c486'
        c.strokeRect(a + .5, b + .5, 28, 28)
        c.fillStyle = '#ffe3a0'
        c.font = 'bold 16px monospace'
        c.fillText(icons[part.kind] + (part.kind === 'block' ? '' : '→↓←↑'[part.face]), a + 14, b + 14)
        c.font = '11px monospace'
        c.fillText((part.rise / 100).toFixed(1), a + 14, b + 26)
        c.restore()
      }
      if (pin && index(pin.x, pin.y) === i) {
        c.fillStyle = '#7bdfd3'
        c.fillText('⚑', a + 14, b + 22)
      }
    }
  }
}
