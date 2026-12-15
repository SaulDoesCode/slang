// Drive the actual two-paddle game at deterministic times. Timing includes
// simulation, command encoding and completion, excluding browser presentation.
export const replaySprites = async () => {
  const el = id => document.getElementById(id)
  const device = window.courtDevice
  const original = GPURenderPassEncoder.prototype.draw
  const raf = window.requestAnimationFrame
  const now = performance.now.bind(performance)
  let advance
  let count = 0
  let peak = 0
  let calls = 0
  GPURenderPassEncoder.prototype.draw = function (...args) {
    if (args[0] === 4) {
      count = args[1]
      peak = Math.max(count, peak)
      calls++
    }
    return original.apply(this, args)
  }
  window.requestAnimationFrame = fn => { advance = fn; return 0 }
  try {
    el('sound').click()
    el('mode').click()
    if (count !== 3) throw new Error('Expected two paddles and one ball')
    const origin = now()
    performance.now = () => origin
    el('go').click()
    performance.now = now
    const step = i => {
      calls = 0
      advance(origin + (i + 0.5) * 1000 / 60)
      if (calls !== 1 || count > 155) throw new Error('Invalid sprite batch')
      if (el('status').textContent !== 'Tick ' + i) throw new Error('Simulation clock drift')
    }
    for (let i = 1; i <= 8; i++) step(i)
    if (count !== 11) throw new Error('Expected eight trail instances')
    await device.queue.onSubmittedWorkDone()
    const start = now()
    for (let i = 9; i <= 128; i++) {
      step(i)
      if (i % 8 === 0) await device.queue.onSubmittedWorkDone()
    }
    const ms = (now() - start) / 120
    if (peak < 35) throw new Error('Missing impact sprites')
    el('go').click()
    el('reset').click()
    if (count !== 3) throw new Error('Particles survived reset')
    el('flow').click()
    el('go').click()
    const off = now()
    for (let i = 1; i <= 40; i++) {
      advance(off + (i + 0.5) * 1000 / 60)
      if (count > 11) throw new Error('Particles survived Flow off')
    }
    el('go').click()
    el('flow').click()
    el('mode').click()
    return { frames: 120, ms, peak, peakBytes: peak * 44 }
  } finally {
    performance.now = now
    window.requestAnimationFrame = raf
    GPURenderPassEncoder.prototype.draw = original
  }
}
