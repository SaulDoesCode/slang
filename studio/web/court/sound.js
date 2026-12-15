// A bank contains signed 16-bit little-endian clips. Decode only on audio enable.
export const decode = encoded => {
  const raw = atob(encoded)
  const data = new Float32Array(raw.length / 2)
  for (let i = 0; i < data.length; i++) {
    const word = raw.charCodeAt(2 * i) | (raw.charCodeAt(2 * i + 1) << 8)
    data[i] = (word << 16 >> 16) / 32768
  }
  return data
}

const column = { wall: 0, right: 1, hit: 2, miss: 3 }
export const contact = (routes, name, state) => {
  const event = column[name]
  const paddle = state.x === 0 ? state.paddle : (state.rival ?? state.paddle)
  const index = event < 2 ? state.y : Math.abs(state.y - paddle)
  return routes[index][event]
}
