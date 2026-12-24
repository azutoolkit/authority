<script setup lang="ts">
import type { SignInDay } from '~/types/api'

/** Sign-ins of each day: bars that went well, with the refused ones on top. The table view holds the same numbers. */
const props = defineProps<{ days: SignInDay[] }>()
// Drawn at the size it has, so that its text keeps its own
const frame = ref<HTMLElement | null>(null)
const { width } = useElementSize(frame)
const WIDTH = computed(() => Math.max(280, width.value))
const HEIGHT = 220
const LEFT = 34
const BOTTOM = 22
const TOP = 8

const active = ref<number | null>(null)
const asTable = ref(false)

/** The next round number at or above the highest bar. */
const top = computed(() => {
  const highest = Math.max(4, ...props.days.map((day) => day.signed_in + day.refused))
  const step = 10 ** Math.floor(Math.log10(highest))
  return [1, 2, 4, 5, 10].map((n) => n * step).find((n) => n >= highest)!
})
const plot = HEIGHT - TOP - BOTTOM
const scale = (n: number) => (n / top.value) * plot
const slot = computed(() => (WIDTH.value - LEFT) / Math.max(1, props.days.length))
/** How many days share a label where there is no room for all. */
const labelEvery = computed(() => Math.ceil(52 / slot.value))
const bar = computed(() => Math.min(24, slot.value * 0.6))

const bars = computed(() => props.days.map((day, i) => {
  const x = LEFT + i * slot.value + (slot.value - bar.value) / 2
  const good = scale(day.signed_in)
  const refused = scale(day.refused)
  // 2px of the card between the two parts, so that they are told apart without colour
  const gap = day.signed_in && day.refused ? 2 : 0
  return { day, x, good, refused: day.refused ? Math.max(2, refused - gap) : 0, gap, base: HEIGHT - BOTTOM }
}))
/** A bar with its upper corners rounded. */
const shape = (x: number, bottom: number, height: number, width: number) => {
  const r = Math.min(4, height)
  return `M${x} ${bottom}v${-(height - r)}q0 ${-r} ${r} ${-r}h${width - 2 * r}q${r} 0 ${r} ${r}v${height - r}z`
}
const dayName = (date: string) => new Date(`${date}T00:00:00Z`).toLocaleDateString('en', { month: 'short', day: 'numeric', timeZone: 'UTC' })
const shown = computed(() => (active.value === null ? null : bars.value[active.value] ?? null))

function move(event: KeyboardEvent) {
  const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key]
  if (!step) return
  event.preventDefault()
  active.value = Math.min(props.days.length - 1, Math.max(0, (active.value ?? (step > 0 ? -1 : props.days.length)) + step))
}
</script>

<template>
  <Card>
    <CardHeader class="flex-row flex-wrap items-center justify-between gap-3">
      <div class="space-y-1">
        <CardTitle>Sign-ins</CardTitle>
        <CardDescription>The last {{ days.length }} days, in UTC</CardDescription>
      </div>
      <div class="flex items-center gap-4 text-xs text-muted-foreground">
        <span class="flex items-center gap-1.5"><span class="size-2.5 rounded-[2px] bg-chart-1" aria-hidden="true" /> Signed in</span>
        <span class="flex items-center gap-1.5"><span class="size-2.5 rounded-[2px] bg-chart-2" aria-hidden="true" /> Refused</span>
        <Button variant="ghost" size="sm" :aria-pressed="asTable" @click="asTable = !asTable">{{ asTable ? 'Chart' : 'Table' }}</Button>
      </div>
    </CardHeader>
    <CardContent>
      <Table v-if="asTable" aria-label="Sign-ins by day">
        <TableHeader><TableRow><TableHead>Day</TableHead><TableHead class="text-right">Signed in</TableHead><TableHead class="text-right">Refused</TableHead></TableRow></TableHeader>
        <TableBody>
          <TableRow v-for="day in days" :key="day.date"><TableCell>{{ day.date }}</TableCell><TableCell class="text-right font-mono tabular-nums">{{ day.signed_in }}</TableCell><TableCell class="text-right font-mono tabular-nums">{{ day.refused }}</TableCell></TableRow>
        </TableBody>
      </Table>
      <div v-else ref="frame" class="relative" @mouseleave="active = null">
        <svg :viewBox="`0 0 ${WIDTH} ${HEIGHT}`" class="block w-full rounded-md outline-none focus-visible:ring-2 focus-visible:ring-ring" role="img" tabindex="0" aria-label="Sign-ins by day. Use the arrow keys to read each day, or the Table button for all of them." @keydown="move" @blur="active = null">
          <g v-for="tick in [0, top / 2, top]" :key="tick">
            <line :x1="LEFT" :x2="WIDTH" :y1="HEIGHT - BOTTOM - scale(tick)" :y2="HEIGHT - BOTTOM - scale(tick)" class="stroke-border" stroke-width="1" />
            <text :x="LEFT - 8" :y="HEIGHT - BOTTOM - scale(tick) + 4" text-anchor="end" class="fill-muted-foreground text-[11px] tabular-nums">{{ tick }}</text>
          </g>
          <g v-for="(b, i) in bars" :key="b.day.date" @mouseenter="active = i">
            <rect :x="LEFT + i * slot" :y="0" :width="slot" :height="HEIGHT" :class="active === i ? 'fill-muted' : 'fill-transparent'" />
            <path v-if="b.good" :d="b.refused ? `M${b.x} ${b.base}v${-b.good}h${bar}v${b.good}z` : shape(b.x, b.base, b.good, bar)" class="fill-chart-1" />
            <path v-if="b.refused" :d="shape(b.x, b.base - b.good - b.gap, b.refused, bar)" class="fill-chart-2" />
            <text v-if="(days.length - 1 - i) % labelEvery === 0" :x="i === days.length - 1 ? WIDTH : LEFT + (i + 0.5) * slot" :y="HEIGHT - 6" :text-anchor="i === days.length - 1 ? 'end' : 'middle'" class="fill-muted-foreground text-[11px]">{{ dayName(b.day.date) }}</text>
          </g>
        </svg>
        <div v-if="shown" class="pointer-events-none absolute top-0 z-10 rounded-md border bg-popover px-3 py-2 text-xs" :style="{ left: `clamp(0px, calc(${((shown.x + bar / 2) / WIDTH) * 100}% - 4rem), calc(100% - 8rem))` }" role="status">
          <p class="font-medium">{{ dayName(shown.day.date) }}</p>
          <p class="text-muted-foreground"><span class="font-mono text-foreground">{{ shown.day.signed_in }}</span> signed in</p>
          <p class="text-muted-foreground"><span class="font-mono text-foreground">{{ shown.day.refused }}</span> refused</p>
        </div>
      </div>
    </CardContent>
  </Card>
</template>
