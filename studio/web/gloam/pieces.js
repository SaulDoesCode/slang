// Shared editor, renderer and simulation vocabulary.
export const kinds = ['ledge', 'wall', 'ladder', 'rope', 'block']
export const faces = [[1, 0], [0, 1], [-1, 0], [0, -1]]
export const rises = [60, 120, 180, 240, 300]
export const finishes = {
  oak: ['Oak', '#96603d', 'boards'], moss: ['Moss', '#687354', 'brick'],
  clay: ['Clay', '#ac6147', 'brick'], slate: ['Slate', '#5f708b', 'brick'],
  jade: ['Jade', '#347672', 'tile'], wine: ['Wine', '#8e3a50', 'tile'],
  ivory: ['Ivory', '#d8b883', 'tile'], ash: ['Ash', '#807576', 'boards']
}
export const skins = Object.keys(finishes)
export const index = (x, y) => Math.floor(y) * 19 + Math.floor(x)
export const pieceAt = (s, x, y) => s.pieces[index(x, y)]
export const validPiece = p => p && kinds.includes(p.kind) && rises.includes(p.rise) &&
  Number.isInteger(p.face) && p.face >= 0 && p.face < 4 && skins.includes(p.skin)
export const maxPieces = 48

// Each finish is drawn from the same recipe for the map, swatches and texture atlas.
export const texture = name => {
  const [, color, style] = finishes[name]
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = 64
  const ctx = canvas.getContext('2d')
  const rect = (fill, ...args) => { ctx.fillStyle = fill; ctx.fillRect(...args) }
  let seed = skins.indexOf(name) + 17
  const rand = () => (seed = seed * 16807 % 2147483647) / 2147483647
  rect('#211c24', 0, 0, 64, 64)
  const w = style === 'boards' ? 16 : 32
  const h = style === 'boards' ? 64 : style === 'brick' ? 16 : 32
  for (let y = 0; y < 64; y += h) {
    for (let x = style === 'brick' && y % 32 ? -16 : 0; x < 64; x += w) {
      rect(color, x, y, w - 1, h - 1)
      rect('rgba(0,0,0,' + rand() * .22 + ')', x, y, w - 1, h - 1)
      rect('#fff4cf68', x, y, w - 1, 1)
      rect('#fff4cf32', x, y, 1, h - 1)
      rect('#15132070', x, y + h - 3, w - 1, 2)
      for (let i = 0; i < 72; i++) rect(rand() > .5 ? '#fff3c217' : '#180f2622',
        x + Math.floor(rand() * (w - 2)), y + Math.floor(rand() * h),
        style === 'boards' ? 1 : 3, style === 'boards' ? 15 : 1)
      if (style === 'tile') {
        ctx.save()
        ctx.translate(x + 16, y + 16)
        ctx.rotate(Math.PI / 4)
        ctx.strokeStyle = '#dab372'
        ctx.strokeRect(-9, -9, 18, 18)
        rect('#e1b976', -2, -2, 4, 4)
        ctx.restore()
      }
    }
  }
  return canvas
}
