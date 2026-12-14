import { Rt } from '../s.js'

// The integer clock tracks all elapsed ticks, even if a frame misses its budget.
export const clock = (initial, advance, limit = 8) => {
  let previous = initial
  let current = initial
  let ticks = 0
  return elapsedUs => {
    const units = elapsedUs * 60
    const due = Math.floor(units / 1000000)
    const until = Math.min(due, ticks + limit)
    while (ticks < until) {
      previous = current
      current = advance(ticks++)
    }
    const alpha = Math.min(1, (units - ticks * 1000000) / 1000000)
    const blend = key => previous[key] + alpha * (current[key] - previous[key])
    return { ticks, pending: due - ticks, alpha, current, x: blend('x'), y: blend('y'), paddle: blend('paddle'), rival: current.rival == null ? null : blend('rival') }
  }
}

const machine = (source, ...args) => {
  let output
  const rt = new Rt({ write: s => { output += s } })
  rt.setArgv(args)
  const run = code => {
    output = ''
    const result = rt.runText(code)
    if (result !== 'done') throw new Error(result?.error || 'Program stopped')
    return output.trim()
  }
  return { run, initial: run(source) }
}

const commands = [0, 1, 2, 3].map(key => `{${key}} inputs /l 1 step &&&`)
const pairs = commands.map((_, left) => commands.map((_, right) =>
  `{${left}} inputs /l {${right}} other /l 1 step &&&`))
export const game = (source, ...options) => {
  const { run } = machine(source, '', ...options)
  const duo = options[0] === 'duo'
  return (key, other = 0) => {
    const row = run(duo ? pairs[key][other] : commands[key])
    const fields = row.split(/\s+/)
    const [tick, x, y, dx, dy, paddle, hits, misses] = fields.slice(0, 8).map(Number)
    if (duo) {
      const [rival, returns, faults] = fields.slice(8, 11).map(Number)
      return { tick, x, y, dx, dy, paddle, hits, misses, rival, returns, faults, events: fields.slice(11), row }
    }
    return { tick, x, y, dx, dy, paddle, hits, misses, events: fields.slice(8), row }
  }
}

export const periods = { wall: 128, right: 96, hit: 64, miss: 256 }
export const tones = source => Object.entries(periods).map(([name, period]) => {
  const { initial } = machine(source, String(period))
  return [name, Float32Array.from(initial.split(/\s+/), s => Number(s) / 32768)]
})
