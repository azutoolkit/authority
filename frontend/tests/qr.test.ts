import { describe, expect, it } from 'vitest'
import { encodeQr, formatBits, MAX_VERSION, qrCapacity, qrPath, reedSolomon } from '~/utils/qr'

describe('Reed–Solomon check bytes', () => {
  it('match the published example for HELLO WORLD at version 1, level M', () => {
    const data = [32, 91, 11, 120, 209, 114, 220, 77, 67, 64, 236, 17, 236, 17, 236, 17]

    expect(reedSolomon(data, 10)).toEqual([196, 35, 39, 119, 235, 215, 231, 226, 93, 23])
  })
})

describe('format information', () => {
  it('has the standard values for level M with each mask', () => {
    // From the standard's table: level M (bits 00) with masks 0 to 7.
    const expected = [0x5412, 0x5125, 0x5e7c, 0x5b4b, 0x45f9, 0x40ce, 0x4f97, 0x4aa0]
    expect(Array.from({ length: 8 }, (_, mask) => formatBits(0, mask))).toEqual(expected)
  })
})

describe('encodeQr', () => {
  const finder = (m: boolean[][], x: number, y: number) => {
    for (let dy = 0; dy < 7; dy++) {
      for (let dx = 0; dx < 7; dx++) {
        const edge = dx === 0 || dx === 6 || dy === 0 || dy === 6
        const core = dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4
        expect(m[y + dy]![x + dx]).toBe(edge || core)
      }
    }
  }

  it('draws a square code with the three finder patterns, the timing lines and the always-dark square', () => {
    const m = encodeQr('hello')!
    const n = m.length

    expect(n).toBe(21) // version 1
    m.forEach((row) => expect(row.length).toBe(n))
    finder(m, 0, 0)
    finder(m, n - 7, 0)
    finder(m, 0, n - 7)
    for (let i = 8; i < n - 8; i++) expect(m[6]![i]).toBe(i % 2 === 0)
    for (let i = 8; i < n - 8; i++) expect(m[i]![6]).toBe(i % 2 === 0)
    expect(m[n - 8]![8]).toBe(true)
  })

  it('grows to the smallest version that holds the text, with the size the standard gives', () => {
    expect(encodeQr('x'.repeat(14))!.length).toBe(21) // 14 bytes fit version 1
    expect(encodeQr('x'.repeat(15))!.length).toBe(25) // version 2
    expect(encodeQr('x'.repeat(100))!.length).toBe(41) // version 6
    expect(encodeQr('x'.repeat(qrCapacity()))!.length).toBe(MAX_VERSION * 4 + 17)
    expect(qrCapacity(1)).toBe(14)
    expect(qrCapacity(MAX_VERSION)).toBe(213)
  })

  it('is null for text that does not fit, and is the same every time for the same text', () => {
    expect(encodeQr('x'.repeat(qrCapacity() + 1))).toBeNull()
    expect(encodeQr('otpauth://totp/x?secret=ABC')).toEqual(encodeQr('otpauth://totp/x?secret=ABC'))
    expect(encodeQr('a')).not.toEqual(encodeQr('b'))
  })

  it('takes UTF-8 text by its bytes', () => {
    const text = 'é☃ ✓'.repeat(4) // 8 characters, 4 * (2 + 3 + 1 + 3) = 36 bytes
    expect(encodeQr(text)!.length).toBe(29) // version 3 holds 42 bytes at level M; version 2 only 26
  })
})

describe('qrPath', () => {
  it('draws one square per dark module inside a quiet zone', () => {
    const { path, size } = qrPath([[true, false], [false, true]], 2)

    expect(size).toBe(6)
    expect(path).toBe('M2 2h1v1h-1zM3 3h1v1h-1z')
  })
})
