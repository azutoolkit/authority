import { readdirSync, readFileSync, statSync } from 'node:fs'
import { extname, join, relative, sep } from 'node:path'
import { fileURLToPath } from 'node:url'
import { describe, expect, it } from 'vitest'

// The "Look and feel" rules of README.md that a text search can hold: the console's sources use the theme tokens only,
// stay flat, and do not move. A finding is printed as file:line.

const root = fileURLToPath(new URL('..', import.meta.url))

/** What ships: the console's sources. */
const SOURCES = ['components', 'pages', 'layouts', 'composables', 'utils', 'assets', 'plugins', 'app.vue']
const SKIPPED = new Set(['node_modules', '.nuxt', '.output', 'tests', 'e2e', 'docs', 'mock'])
const TEXT = new Set(['.vue', '.ts', '.tsx', '.js', '.mjs', '.cjs', '.css', '.svg', '.html', '.json'])

const PALETTE = 'slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose'
const PROPERTY = 'bg|text|border|ring|fill|stroke|from|to|via|outline|decoration|divide|placeholder|caret|accent|shadow'
const OLD_BRAND = '2fc6f4|0ea5e9|22d3ee|8b5cf6|7c3aed|1e2283|4a5cc6|9fb3fe|19cec6|696cff'

interface Rule {
  name: string
  why: string
  pattern: RegExp
}

const RULES: Rule[] = [
  {
    name: 'palette',
    why: 'a raw Tailwind palette colour: use a token (foreground, muted, primary, success, warning, danger, active)',
    pattern: new RegExp(`(?<![\\w-])(?:${PROPERTY})-(?:${PALETTE})-\\d{2,3}(?!\\d)`, 'g'),
  },
  {
    name: 'gradient',
    why: 'a gradient: surfaces are solid',
    pattern: /gradient\(|(?<![\w-])bg-(?:gradient|linear|radial|conic)-/gi,
  },
  {
    name: 'blur',
    why: 'blur: surfaces are solid',
    // `el.blur()` and `onBlur(` are DOM calls, not the CSS function.
    pattern: /backdrop-blur|backdrop-filter|(?<![\w.$])blur\(|(?<![\w-])blur-(?:xs|sm|md|lg|xl|2xl|3xl|\[)/g,
  },
  {
    name: 'shadow',
    why: 'a drop shadow: depth is a 1px border and a surface step',
    pattern: /shadow-(?:xs|sm|md|lg|xl|2xl|\[)|box-shadow\s*:(?!\s*none\b)[^;}\n]*|boxShadow\s*:(?!\s*['"`]none['"`])[^,}\n]*/g,
  },
  {
    name: 'radius',
    why: 'a radius above the panel radius (rounded-lg)',
    pattern: /(?<![\w-])rounded(?:-(?:t|r|b|l|s|e|tl|tr|br|bl|ss|se|ee|es))?-(?:xl|2xl|3xl)(?![\w-])/g,
  },
  {
    name: 'decorative-animation',
    why: 'a decorative animation: only spinners and skeleton placeholders move',
    pattern: /(?<![\w-])animate-(?:ping|bounce)(?![\w-])/g,
  },
  {
    name: 'overlay-motion',
    why: 'an overlay that zooms or slides, or a transition above 150 ms: overlays fade in at most 150 ms',
    pattern: /(?<![\w-])(?:zoom-(?:in|out)-\d+|slide-(?:in-from|out-to)-[a-z]+|duration-(?:200|300|500|700|1000))(?![\w-])/g,
  },
  {
    name: 'old-brand',
    why: 'a colour of the previous brand',
    pattern: new RegExp(`#(?:${OLD_BRAND})(?![0-9a-f])`, 'gi'),
  },
]

/** Places where a rule is knowingly not applied. Keep it short: every entry needs its reason, and an entry that no
    longer matches anything fails the suite. (`bg-white` behind the QR code in pages/security.vue needs no entry: a QR
    code is black on white in both themes, and `white` is not a palette step.) */
const EXEMPT: { file: string, rule: string, reason: string }[] = []

interface Finding {
  file: string
  line: number
  rule: string
  text: string
}

function files(path: string, out: string[] = []): string[] {
  const stat = statSync(path)
  if (stat.isFile()) {
    if (TEXT.has(extname(path))) out.push(path)
    return out
  }
  for (const entry of readdirSync(path)) {
    if (!SKIPPED.has(entry)) files(join(path, entry), out)
  }
  return out
}

function scan(text: string, file: string, rules: Rule[] = RULES): Finding[] {
  const found: Finding[] = []
  text.split('\n').forEach((content, index) => {
    for (const rule of rules) {
      for (const match of content.matchAll(rule.pattern)) {
        found.push({ file, line: index + 1, rule: rule.name, text: match[0] })
      }
    }
  })
  return found
}

function findings(): Finding[] {
  return SOURCES.flatMap(source => files(join(root, source))).flatMap((path) => {
    return scan(readFileSync(path, 'utf8'), relative(root, path).split(sep).join('/'))
  })
}

const exempt = (finding: Finding) => EXEMPT.some(entry => entry.file === finding.file && entry.rule === finding.rule)

function report(found: Finding[]): string {
  return RULES.flatMap((rule) => {
    const hits = found.filter(finding => finding.rule === rule.name)
    if (!hits.length) return []
    return [`${rule.name}: ${rule.why}`, ...hits.map(hit => `  ${hit.file}:${hit.line}  ${hit.text}`)]
  }).join('\n')
}

describe('the design guardrails', () => {
  const all = findings()

  it('read every kind of source the console ships', () => {
    const scanned = SOURCES.flatMap(source => files(join(root, source))).map(path => relative(root, path).split(sep).join('/'))
    expect(scanned).toContain('assets/css/main.css')
    expect(scanned).toContain('components/ui/badge/index.ts')
    expect(scanned).toContain('pages/index.vue')
    expect(scanned).toContain('layouts/default.vue')
    expect(scanned).toContain('app.vue')
    expect(scanned.some(path => path.includes('node_modules') || path.startsWith('e2e/') || path.startsWith('mock/'))).toBe(false)
  })

  it('hold in the console\'s sources', () => {
    const found = all.filter(finding => !exempt(finding))
    expect(found.length, `\n${report(found)}\n`).toBe(0)
  })

  it('have no exemption that is no longer needed', () => {
    const stale = EXEMPT.filter(entry => !all.some(finding => finding.file === entry.file && finding.rule === entry.rule))
    expect(stale).toEqual([])
  })

  // The rules themselves: each one finds what it is for and leaves the allowed spellings alone.
  it.each([
    ['palette', 'class="border-sky-500/40 dark:text-slate-200"', 2],
    ['palette', 'class="bg-white text-foreground border-border bg-primary/10 text-success"', 0],
    ['gradient', 'background: linear-gradient(90deg, red, blue)', 1],
    ['gradient', 'class="bg-gradient-to-r"', 1],
    ['gradient', 'ctx.createLinearGradient(0, 0, 0, 200)', 1],
    ['blur', 'class="backdrop-blur-sm"', 1],
    ['blur', 'filter: blur(4px); backdrop-filter: none', 2],
    ['blur', 'input.blur(); onBlur(event); @blur="save"', 0],
    ['shadow', 'class="shadow-lg shadow-[0_0_8px_red] drop-shadow-md"', 3],
    ['shadow', '.card { box-shadow: 0 1px 2px #000; }', 1],
    ['shadow', '.card { box-shadow: none; } class="shadow-none"', 0],
    ['radius', 'class="rounded-xl rounded-t-2xl"', 2],
    ['radius', 'class="rounded-lg rounded-md rounded-full" --radius-xl: var(--radius)', 0],
    ['decorative-animation', 'class="animate-ping animate-bounce"', 2],
    ['decorative-animation', 'class="animate-spin animate-pulse motion-reduce:animate-none"', 0],
    ['overlay-motion', 'class="zoom-in-95 slide-in-from-right duration-300"', 3],
    ['overlay-motion', 'class="fade-in-0 duration-150 transition-colors"', 0],
    ['old-brand', 'color: #2FC6F4; stroke: "#696cff"', 2],
    ['old-brand', 'color: #ea580c; color: #0ea5e9ff', 0],
  ])('rule %s on %s', (name, sample, count) => {
    const rule = RULES.find(candidate => candidate.name === name)!
    expect(scan(sample, 'sample', [rule]).length).toBe(count)
  })
})
