import { texture, skins } from './pieces.js'
import { s3Lane as shade } from '../../../target/gloam/finish.mjs'

export const defaults = [0, 100, 0, 0, 1]
export const ranges = [['Light', -80, 80], ['Contrast', 30, 190], ['Warmth', -70, 70], ['Grain', 0, 60], ['Repeat', 1, 4]]
export const validFinishes = recipes => recipes && typeof recipes === 'object' && !Array.isArray(recipes) &&
  Object.entries(recipes).every(([name, values]) => skins.includes(name) && Array.isArray(values) &&
    values.length === ranges.length && values.every((v, i) =>
      Number.isInteger(v) && v >= ranges[i][1] && v <= ranges[i][2]))

export const finishTile = (name, recipes) => {
  const tile = texture(name)
  if (!recipes?.[name]) return tile
  const [light, contrast, warmth, grain, repeat] = recipes[name]
  const ctx = tile.getContext('2d')
  const source = ctx.getImageData(0, 0, 64, 64).data
  const result = ctx.createImageData(64, 64)
  const rgb = result.data
  let seed = 199
  for (let i = 0; i < 4096; i++) {
    const j = (((i >> 6) * repeat % 64) * 64 + (i % 64) * repeat % 64) * 4
    seed = seed * 16807 % 2147483647
    const bias = light + grain * (seed / 1073741824 - 1)
    rgb[i * 4] = shade(source[j], contrast, bias + warmth)
    rgb[i * 4 + 1] = shade(source[j + 1], contrast, bias)
    rgb[i * 4 + 2] = shade(source[j + 2], contrast, bias - warmth)
    rgb[i * 4 + 3] = 255
  }
  ctx.putImageData(result, 0, 0)
  return tile
}

// Patch only the eight editable rectangles. Game and editor use the same atlas layout.
export const refreshTiles = ({ pixels, regions }, recipes) => {
  for (const name of skins) {
    const [x, y] = regions[name]
    const rgba = finishTile(name, recipes).getContext('2d').getImageData(0, 0, 64, 64).data
    for (let j = 0; j < 64; j++) {
      pixels.set(rgba.subarray(j * 256, j * 256 + 256), ((y - .5 + j) * 512 + x - .5) * 4)
    }
  }
}
