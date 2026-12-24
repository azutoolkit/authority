/**
 * A QR code encoder, small enough to live here instead of in a dependency: byte mode, error correction level M, versions 1
 * to 10 (up to 213 bytes), which is plenty for an `otpauth://` address. It follows the ISO/IEC 18004 layout; `qr.test.ts`
 * checks the parts that have published test values (Reed–Solomon codes, format bits) and the fixed patterns.
 */

const ECC_PER_BLOCK = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26] // level M, by version
const BLOCKS = [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5]
const FORMAT_BITS_M = 0 // the two bits that name level M in the format information
export const MAX_VERSION = 10

/** The squares of the finished code, `true` for a dark one; `matrix[y][x]`. */
export type QrMatrix = boolean[][]

function rawModules(version: number): number {
  let result = (16 * version + 128) * version + 64
  if (version >= 2) {
    const align = Math.floor(version / 7) + 2
    result -= (25 * align - 10) * align - 55
    if (version >= 7) result -= 36
  }
  return result
}

const rawCodewords = (version: number) => Math.floor(rawModules(version) / 8)
const dataCapacity = (version: number) => rawCodewords(version) - ECC_PER_BLOCK[version]! * BLOCKS[version]!

/** The most bytes of text that fit. */
export function qrCapacity(version = MAX_VERSION): number {
  const countBits = version <= 9 ? 8 : 16
  return Math.floor((dataCapacity(version) * 8 - 4 - countBits) / 8)
}

function alignmentPositions(version: number): number[] {
  if (version === 1) return []
  const count = Math.floor(version / 7) + 2
  const size = version * 4 + 17
  const step = Math.ceil((version * 4 + 4) / (count * 2 - 2)) * 2
  const result = [6]
  for (let position = size - 7; result.length < count; position -= step) result.splice(1, 0, position)
  return result
}

function gfMultiply(x: number, y: number): number {
  let z = 0
  for (let i = 7; i >= 0; i--) {
    z = (z << 1) ^ ((z >>> 7) * 0x11d)
    z ^= ((y >>> i) & 1) * x
  }
  return z
}

/** The generator polynomial of a Reed–Solomon code with `degree` check bytes (without its leading 1). */
function rsDivisor(degree: number): number[] {
  const result: number[] = new Array(degree).fill(0)
  result[degree - 1] = 1
  let root = 1
  for (let i = 0; i < degree; i++) {
    for (let j = 0; j < result.length; j++) {
      result[j] = gfMultiply(result[j]!, root)
      if (j + 1 < result.length) result[j]! ^= result[j + 1]!
    }
    root = gfMultiply(root, 0x02)
  }
  return result
}

/** The `degree` check bytes for `data`. */
export function reedSolomon(data: number[], degree: number): number[] {
  const divisor = rsDivisor(degree)
  const result: number[] = new Array(degree).fill(0)
  for (const byte of data) {
    const factor = byte ^ result.shift()!
    result.push(0)
    divisor.forEach((coefficient, i) => (result[i]! ^= gfMultiply(coefficient, factor)))
  }
  return result
}

/** The 15 format bits (level, mask, BCH check, XOR mask) as the standard defines them. */
export function formatBits(level: number, mask: number): number {
  const data = (level << 3) | mask
  let rest = data
  for (let i = 0; i < 10; i++) rest = (rest << 1) ^ ((rest >>> 9) * 0x537)
  return ((data << 10) | rest) ^ 0x5412
}

const bit = (value: number, index: number) => ((value >>> index) & 1) !== 0

class Builder {
  readonly version: number
  readonly size: number
  readonly modules: boolean[][]
  readonly isFunction: boolean[][]

  constructor(version: number, codewords: number[]) {
    this.version = version
    this.size = version * 4 + 17
    this.modules = Array.from({ length: this.size }, () => new Array<boolean>(this.size).fill(false))
    this.isFunction = Array.from({ length: this.size }, () => new Array<boolean>(this.size).fill(false))
    this.drawFunctionPatterns()
    this.drawCodewords(codewords)
    let best = 0
    let lowest = Infinity
    for (let mask = 0; mask < 8; mask++) {
      this.applyMask(mask)
      this.drawFormat(mask)
      const penalty = this.penalty()
      if (penalty < lowest) {
        best = mask
        lowest = penalty
      }
      this.applyMask(mask) // undo
    }
    this.applyMask(best)
    this.drawFormat(best)
  }

  private set(x: number, y: number, dark: boolean) {
    this.modules[y]![x] = dark
    this.isFunction[y]![x] = true
  }

  private drawFunctionPatterns() {
    for (let i = 0; i < this.size; i++) {
      this.set(6, i, i % 2 === 0)
      this.set(i, 6, i % 2 === 0)
    }
    this.finder(3, 3)
    this.finder(this.size - 4, 3)
    this.finder(3, this.size - 4)
    const positions = alignmentPositions(this.version)
    const last = positions.length - 1
    positions.forEach((x, i) =>
      positions.forEach((y, j) => {
        if ((i === 0 && j === 0) || (i === 0 && j === last) || (i === last && j === 0)) return
        this.alignment(x, y)
      }),
    )
    this.drawFormat(0) // reserves the squares; the real bits come once the mask is known
    this.drawVersion()
  }

  private finder(cx: number, cy: number) {
    for (let dy = -4; dy <= 4; dy++) {
      for (let dx = -4; dx <= 4; dx++) {
        const distance = Math.max(Math.abs(dx), Math.abs(dy))
        const x = cx + dx
        const y = cy + dy
        if (x >= 0 && x < this.size && y >= 0 && y < this.size) this.set(x, y, distance !== 2 && distance !== 4)
      }
    }
  }

  private alignment(cx: number, cy: number) {
    for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) this.set(cx + dx, cy + dy, Math.max(Math.abs(dx), Math.abs(dy)) !== 1)
  }

  private drawFormat(mask: number) {
    const bits = formatBits(FORMAT_BITS_M, mask)
    for (let i = 0; i <= 5; i++) this.set(8, i, bit(bits, i))
    this.set(8, 7, bit(bits, 6))
    this.set(8, 8, bit(bits, 7))
    this.set(7, 8, bit(bits, 8))
    for (let i = 9; i < 15; i++) this.set(14 - i, 8, bit(bits, i))
    for (let i = 0; i < 8; i++) this.set(this.size - 1 - i, 8, bit(bits, i))
    for (let i = 8; i < 15; i++) this.set(8, this.size - 15 + i, bit(bits, i))
    this.set(8, this.size - 8, true) // the one square that is always dark
  }

  private drawVersion() {
    if (this.version < 7) return
    let rest = this.version
    for (let i = 0; i < 12; i++) rest = (rest << 1) ^ ((rest >>> 11) * 0x1f25)
    const bits = (this.version << 12) | rest
    for (let i = 0; i < 18; i++) {
      const dark = bit(bits, i)
      const a = this.size - 11 + (i % 3)
      const b = Math.floor(i / 3)
      this.set(a, b, dark)
      this.set(b, a, dark)
    }
  }

  private drawCodewords(data: number[]) {
    let i = 0
    for (let right = this.size - 1; right >= 1; right -= 2) {
      if (right === 6) right = 5
      for (let vert = 0; vert < this.size; vert++) {
        for (let j = 0; j < 2; j++) {
          const x = right - j
          const upward = ((right + 1) & 2) === 0
          const y = upward ? this.size - 1 - vert : vert
          if (!this.isFunction[y]![x] && i < data.length * 8) {
            this.modules[y]![x] = bit(data[i >>> 3]!, 7 - (i & 7))
            i++
          }
        }
      }
    }
  }

  private applyMask(mask: number) {
    for (let y = 0; y < this.size; y++) {
      for (let x = 0; x < this.size; x++) {
        let invert: boolean
        switch (mask) {
          case 0: invert = (x + y) % 2 === 0; break
          case 1: invert = y % 2 === 0; break
          case 2: invert = x % 3 === 0; break
          case 3: invert = (x + y) % 3 === 0; break
          case 4: invert = (Math.floor(x / 3) + Math.floor(y / 2)) % 2 === 0; break
          case 5: invert = ((x * y) % 2) + ((x * y) % 3) === 0; break
          case 6: invert = (((x * y) % 2) + ((x * y) % 3)) % 2 === 0; break
          default: invert = (((x + y) % 2) + ((x * y) % 3)) % 2 === 0
        }
        if (!this.isFunction[y]![x] && invert) this.modules[y]![x] = !this.modules[y]![x]
      }
    }
  }

  /** The standard's four penalty rules; the mask with the lowest score has the fewest long runs and finder look-alikes. */
  private penalty(): number {
    let result = 0
    const lines: boolean[][] = []
    for (let y = 0; y < this.size; y++) lines.push(this.modules[y]!)
    for (let x = 0; x < this.size; x++) lines.push(this.modules.map((row) => row[x]!))
    for (const line of lines) {
      let run = 1
      for (let i = 1; i <= line.length; i++) {
        if (i < line.length && line[i] === line[i - 1]) run++
        else {
          if (run >= 5) result += 3 + (run - 5)
          run = 1
        }
      }
      const text = line.map((dark) => (dark ? '1' : '0')).join('')
      for (const pattern of ['10111010000', '00001011101']) for (let at = text.indexOf(pattern); at !== -1; at = text.indexOf(pattern, at + 1)) result += 40
    }
    for (let y = 0; y < this.size - 1; y++) {
      for (let x = 0; x < this.size - 1; x++) {
        const color = this.modules[y]![x]
        if (color === this.modules[y]![x + 1] && color === this.modules[y + 1]![x] && color === this.modules[y + 1]![x + 1]) result += 3
      }
    }
    const dark = this.modules.reduce((sum, row) => sum + row.filter(Boolean).length, 0)
    const total = this.size * this.size
    result += (Math.ceil(Math.abs(dark * 20 - total * 10) / total) - 1) * 10
    return result
  }
}

/** Splits `data` into blocks, adds their check bytes and interleaves them, as the standard orders the codewords. */
function withChecks(data: number[], version: number): number[] {
  const blocks = BLOCKS[version]!
  const checkLength = ECC_PER_BLOCK[version]!
  const raw = rawCodewords(version)
  const shortBlocks = blocks - (raw % blocks)
  const shortLength = Math.floor(raw / blocks)
  const parts: number[][] = []
  for (let i = 0, k = 0; i < blocks; i++) {
    const chunk = data.slice(k, k + shortLength - checkLength + (i < shortBlocks ? 0 : 1))
    k += chunk.length
    const checks = reedSolomon(chunk, checkLength)
    if (i < shortBlocks) chunk.push(0) // padded so every block is the same length when interleaving
    parts.push(chunk.concat(checks))
  }
  const result: number[] = []
  for (let i = 0; i < parts[0]!.length; i++) parts.forEach((part, j) => {
    if (i !== shortLength - checkLength || j >= shortBlocks) result.push(part[i]!)
  })
  return result
}

/** The code for `text` (as UTF-8), or `null` when it is longer than a version 10 code holds (`qrCapacity()` bytes). */
export function encodeQr(text: string): QrMatrix | null {
  const bytes = Array.from(new TextEncoder().encode(text))
  for (let version = 1; version <= MAX_VERSION; version++) {
    if (bytes.length > qrCapacity(version)) continue

    const bits: number[] = []
    const push = (value: number, count: number) => {
      for (let i = count - 1; i >= 0; i--) bits.push((value >>> i) & 1)
    }
    push(0b0100, 4) // byte mode
    push(bytes.length, version <= 9 ? 8 : 16)
    bytes.forEach((byte) => push(byte, 8))
    const capacityBits = dataCapacity(version) * 8
    push(0, Math.min(4, capacityBits - bits.length))
    push(0, (8 - (bits.length % 8)) % 8)
    const data: number[] = []
    for (let i = 0; i < bits.length; i += 8) data.push(parseInt(bits.slice(i, i + 8).join(''), 2))
    for (let pad = 0xec; data.length < dataCapacity(version); pad ^= 0xec ^ 0x11) data.push(pad)
    return new Builder(version, withChecks(data, version)).modules
  }
  return null
}

/** An SVG path (`M x y h1 v1 h-1 z` per dark square) for the matrix, with a quiet zone of `border` squares around it. */
export function qrPath(matrix: QrMatrix, border = 4): { path: string; size: number } {
  const parts: string[] = []
  matrix.forEach((row, y) => row.forEach((dark, x) => dark && parts.push(`M${x + border} ${y + border}h1v1h-1z`)))
  return { path: parts.join(''), size: matrix.length + border * 2 }
}
