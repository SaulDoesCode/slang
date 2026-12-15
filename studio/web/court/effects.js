// Keep bursts in a fixed ring. Sample their trajectories at the presentation
// tick so a slow frame never changes their velocity, lifetime or spawn order.
export const burstSlots = 6
export const fanSize = 24
export const bursts = (fan, colors) => {
  const slots = Array.from({ length: burstSlots }, () => ({ tick: -Infinity }))
  let cursor = 0
  const clear = () => {
    for (const slot of slots) slot.tick = -Infinity
    cursor = 0
  }
  const emit = (name, state, x, y) => {
    const slot = slots[cursor]
    cursor = (cursor + 1) % burstSlots
    slot.tick = state.tick
    slot.x = x
    slot.y = y
    slot.wall = name === 'wall'
    slot.miss = name === 'miss'
    slot.sign = slot.wall ? state.dy : state.dx
    slot.type = colors[name]
    slot.count = name === 'hit' ? fanSize : slot.miss ? 14 : 8
    slot.speed = name === 'hit' ? 1 : slot.miss ? 0.65 : 0.5
  }
  const draw = (batch, tick) => {
    for (let i = 0; i < burstSlots; i++) {
      const s = slots[(cursor + i) % burstSlots]
      const age = tick - s.tick
      if (age < 0 || age >= 24) continue
      for (let n = 0; n < s.count; n++) {
        const k = ((n + s.tick) % fanSize) * 4
        const remaining = 1 - age / fan[k + 2]
        if (remaining <= 0) continue
        const forward = fan[k] * s.speed * s.sign
        const across = fan[k + 1] * s.speed
        const vx = s.wall ? across : forward
        const vy = s.wall ? forward : across
        const gravity = s.miss ? 0.55 : 0.13
        const x = s.x + vx * age
        const y = s.y + (vy + gravity * age) * age
        const length = fan[k + 3] * (0.5 + remaining)
        batch.add(s.type, x, y, length, 3 + remaining * 4, remaining, Math.atan2(vy + 2 * gravity * age, vx))
      }
    }
  }
  return { emit, draw, clear }
}
