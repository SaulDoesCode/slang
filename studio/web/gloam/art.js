import { s3Pixel } from '../../../target/gloam/fire.mjs'

// Original indexed-size artwork. All surfaces are painted once at load.
let seed = 37
const rand = () => (seed = seed * 16807 % 2147483647) / 2147483647
const surface = (w, h, paint) => {
  const c = document.createElement('canvas')
  c.width = w
  c.height = h
  const ctx = c.getContext('2d')
  const rect = (color, ...args) => { ctx.fillStyle = color; ctx.fillRect(...args) }
  const poly = (color, ...xy) => {
    ctx.fillStyle = color
    ctx.beginPath()
    for (let i = 0; i < xy.length; i += 2) ctx.lineTo(xy[i], xy[i + 1])
    ctx.closePath()
    ctx.fill()
  }
  paint(rect, poly)
  return c
}
const stone = (r, w, h) => {
  r('#242735', 0, 0, 64, 128)
  for (let y = 0; y < 128; y += h) {
    for (let x = -(y / h % 2) * w / 2; x < 64; x += w) {
      const n = 73 + Math.floor(rand() * 32)
      r('rgb(' + n + ',' + (n + 2) + ',' + (n + 8) + ')', x, y, w - 1, h - 1)
      r('#ffffff35', x, y, w - 1, 1)
      r('#00000040', x, y + h - 2, w - 1, 1)
      for (let i = 0; i < 44; i++) r(rand() > .35 ? '#15122828' : '#ffedc922',
        x + Math.floor(rand() * w), y + Math.floor(rand() * h), 1 + Math.floor(rand() * 4), 1)
    }
  }
}
const wall = kind => surface(64, 128, (r, p) => {
  stone(r, 32, 13)
  for (const y of [0, 17, 106, 120]) {
    r('#292439', 0, y, 64, 8)
    r('#878287', 0, y, 64, 5)
    r('#bfb5a3', 0, y, 64, 1)
    r('#514e60', 0, y + 2, 64, 2)
  }
  for (const x of [0, 54]) {
    r('#393947', x, 20, 10, 88)
    r('#87808a', x + 1, 21, 6, 85)
    r('#aba3a0', x + 2, 22, 1, 84)
    for (const y of [23, 28, 98, 103]) r('#b1a89a', x, y, 10, 2)
  }
  if (kind === 'banner') {
    p('#2c1d2b', 15, 16, 51, 16, 51, 77, 33, 93, 15, 77)
    p('#992845', 14, 16, 48, 16, 48, 74, 31, 89, 14, 74)
    for (const x of [16, 44]) r('#df9b4f', x, 17, 2, 57)
    for (let x = 20; x < 44; x += 7) r('#390d263b', x, 18, 3, 55)
    p('#f8bb65', 31, 29, 42, 53, 31, 73, 20, 53)
    p('#6d203d', 31, 37, 38, 53, 31, 65, 24, 53)
    r('#ffdf7a', 29, 49, 4, 8)
    return
  }
  if (kind === '#') return
  const door = kind !== 'W'
  const arch = (color, x, y) => p(color, x, 128, x, y + 22, x + 6, y + 10, 32, y,
    58 - x, y + 10, 64 - x, y + 22, 64 - x, 128)
  arch('#1d1927', 6, 23)
  arch(door ? '#ab8354' : '#617f99', 8, 26)
  arch(door ? '#59322a' : '#53c2de', 10, 29)
  if (door) {
    for (let x = 12; x < 54; x += 7) r('#2d1c23', x, 47, 2, 82)
    for (const y of [54, 96, 117]) {
      r('#211e29', 10, y, 44, 5)
      for (let x = 13; x < 54; x += 8) r('#dfaf5f', x, y + 1, 2, 2)
    }
    p('#faca6e', 32, 61, 44, 78, 32, 95, 20, 78)
    r('#33162b', 29, 73, 6, 6)
    r('#33162b', 30, 77, 4, 7)
    if (kind === 'X') r('#7dffd8', 20, 76, 24, 4)
  } else {
    for (let y = 49; y < 117; y++) {
      r('rgb(45,' + (190 - (y - 49) * 2) + ',178)', 10, y, 44, 1)
      for (let x = 10; x < 54; x++) if ((x + y) % 15 === 0 || (x - y) % 15 === 0) r('#203352', x, y, 1, 1)
    }
    for (const x of [19, 30, 42]) r('#152139', x, 45, 3, 79)
    r('#262639', 9, 112, 46, 16)
    p('#fcf6be', 32, 34, 39, 46, 32, 56, 25, 46)
  }
})
const sprite = kind => surface(48, 80, (r, p) => {
  const black = '#100f1c'
  const gold = '#edab4b'
  const shine = '#fff5ad'
  if (kind === 'guard' || kind === 'back') {
    for (const x of [13, 26]) {
      r(black, x, 51, 9, 28)
      r('#52404a', x, 62, 8, 3)
      r(black, x - 2, 76, 13, 4)
    }
    p(black, 4, 66, 8, 24, 24, 14, 40, 24, 44, 66)
    p('#76223a', 10, 60, 15, 21, 32, 21, 38, 60)
    p('#372037', 17, 58, 20, 26, 31, 24, 35, 58)
    r(gold, 13, 41, 22, 2)
    r('#b37946', 23, 27, 2, 26)
    p('#444459', 6, 29, 11, 21, 24, 18, 37, 21, 42, 29)
    r('#d39851', 6, 28, 36, 2)
    r(black, 16, 9, 16, 15)
    p('#737188', 13, 14, 17, 6, 24, 1, 31, 6, 35, 14)
    r(gold, 14, 13, 20, 2)
    if (kind === 'back') {
      p('#4c1e32', 11, 24, 37, 24, 41, 61, 24, 66, 7, 61)
      p(gold, 24, 30, 31, 43, 24, 56, 17, 43)
      return
    }
    r(shine, 19, 16, 10, 2)
    r('#483443', 4, 34, 3, 30)
    r(gold, 1, 44, 9, 13)
    r(shine, 3, 46, 5, 9)
    return
  }
  if (kind === 'coin') {
    r(gold, 16, 76, 16, 3); r(shine, 18, 76, 10, 1)
    return
  }
  r(black, 9, 75, 30, 5)
  r('#664452', 13, 71, 22, 4)
  r('#33283b', 16, 50, 16, 22)
  r('#ab764f', 16, 50, 3, 21)
  r(black, 8, 45, 32, 7)
  r(gold, 9, 45, 30, 2)
  if (kind === 'L' || kind === 'off') {
    p('#241d30', 6, 35, 42, 35, 34, 46, 14, 46)
    r('#cc7141', 6, 36, 36, 2)
  } else if (kind === 'K') {
    r(gold, 10, 23, 13, 14); r('#603244', 13, 26, 7, 8)
    r(shine, 20, 28, 19, 4); r(gold, 35, 31, 4, 6); r(gold, 29, 31, 3, 4)
  } else {
    r(gold, 21, 12, 6, 32)
    p(gold, 7, 39, 14, 31, 16, 20, 24, 15, 32, 20, 34, 31, 41, 39)
    r(shine, 17, 22, 4, 12); r(shine, 8, 37, 32, 2)
  }
})
export const artwork = () => {
  const tiles = {}
  for (const c of ['#', 'banner', 'D', 'W', 'X']) tiles[c] = wall(c)
  tiles.floor = surface(64, 64, r => stone(r, 32, 32))
  tiles.metal = surface(64, 64, r => {
    r('#495064', 0, 0, 64, 64)
    for (let y = 0; y < 64; y += 8) {
      r('#222637', 0, y, 64, 3)
      r('#888e9c', 0, y + 3, 64, 1)
    }
    for (const x of [2, 58]) {
      r('#857968', x, 0, 4, 64)
      for (const y of [4, 56]) r('#d4be95', x, y, 3, 3)
    }
  })
  tiles.rug = surface(64, 64, r => {
    stone(r, 32, 32)
    r('#831f3bed', 0, 5, 64, 54)
    for (const y of [7, 11, 52, 56]) r('#bb7848', 0, y, 64, 1)
    for (let x = 0; x < 64; x++) {
      const d = Math.abs(x - 32) * .6 | 0
      for (const y of [13 + d, 50 - d]) r('#c6844e', x, y, 1, 1)
    }
  })
  for (const [k, c] of Object.entries(tiles)) tiles[k] = c.getContext('2d').getImageData(0, 0, 64, c.height).data
  const sprites = {}
  for (const k of ['guard', 'back', 'L', 'off', 'K', 'B', 'coin']) sprites[k] = sprite(k)
  const flames = Array.from({ length: 16 }, (_, phase) => {
    const params = [Math.floor(phase / 4) * 8]
    return surface(32, 32, r => {
      for (let y = 0; y < 32; y++) {
        for (let x = 0; x < 32; x++) {
          const color = s3Pixel(x + (phase % 4) * 32, y, params)
          if (color) r('#' + color.toString(16).padStart(6, '0'), x, y, 1, 1)
        }
      }
    })
  })
  return { tiles, sprites, flames }
}

// Gloved hand and equipment share a screen anchor.
export const held = (lamp, on) => surface(96, 90, (r, p) => {
  const dark = '#120f1d'
  const brass = '#c37a39'
  const gold = '#ffcc70'
  p(dark, 30, 90, 16, 44, 26, 33, 52, 37, 92, 90)
  p('#403248', 38, 90, 23, 53, 49, 44, 86, 90)
  p('#675062', 34, 90, 25, 64, 36, 61, 56, 90)
  p(brass, 23, 66, 58, 49, 61, 54, 25, 71)
  p('#251a28', 24, 62, 56, 47, 58, 51, 23, 68)
  if (lamp) {
    r(dark, 14, 17, 25, 22)
    r(brass, 16, 19, 21, 16)
    r(dark, 19, 22, 15, 11)
    r(dark, 4, 35, 45, 52)
    r(brass, 7, 37, 39, 5)
    r(on ? '#ff9c35' : '#51404a', 10, 44, 33, 34)
    if (on) p('#fff8ac', 12, 76, 19, 57, 23, 65, 30, 46, 40, 76)
    for (const x of [9, 24, 41]) r('#4b2e29', x, 42, 3, 38)
    r(gold, 7, 37, 37, 1)
    r(brass, 7, 80, 39, 4)
    return
  }
  p(dark, 16, 47, 12, 24, 19, 20, 26, 24, 30, 44)
  p('#574253', 16, 42, 15, 25, 19, 22, 23, 25, 27, 43)
  p('#271c2b', 25, 54, 31, 28, 46, 24, 58, 43, 45, 55)
  for (let i = 0; i < 3; i++) r('#574050', 34 + i * 6, 30 + i * 4, 5, 11)
  p('#763b2a', 16, 17, 23, 10, 35, 10, 42, 17, 42, 28, 35, 35, 23, 35, 16, 28)
  p(gold, 16, 16, 23, 9, 34, 9, 40, 15, 40, 26, 34, 32, 23, 32, 16, 26)
  p(brass, 19, 17, 24, 12, 33, 12, 37, 16, 37, 25, 33, 29, 24, 29, 19, 25)
  p('#ffeb9a', 28, 12, 33, 20, 28, 28, 23, 20)
  p('#704030', 28, 17, 30, 20, 28, 23, 26, 20)
  p(dark, 16, 49, 21, 30, 28, 26, 36, 28, 35, 37, 28, 49)
  p('#685061', 18, 47, 23, 31, 29, 28, 34, 30, 33, 35, 26, 44)
})
