<script setup lang="ts">
import { useResizeObserver } from '@vueuse/core'

// A box whose content may be wider or taller than it: a table on a phone, a long list. While it scrolls it takes
// keyboard focus and has a name, so the arrow keys can scroll it (a table of plain text has nothing inside to focus).
// While everything fits it is a plain box and adds no tab stop.
defineProps<{ label: string }>()
const box = ref<HTMLElement | null>(null)
const content = computed(() => box.value?.firstElementChild as HTMLElement | null | undefined)
const scrolls = ref(false)
const measure = () => {
  const element = box.value
  scrolls.value = !!element && (element.scrollWidth > element.clientWidth + 1 || element.scrollHeight > element.clientHeight + 1)
}
useResizeObserver(box, measure)
useResizeObserver(content, measure)
onMounted(measure)
</script>

<template>
  <div
    ref="box"
    class="outline-none focus-visible:ring-2 focus-visible:ring-ring"
    :tabindex="scrolls ? 0 : undefined"
    :role="scrolls ? 'region' : undefined"
    :aria-label="scrolls ? label : undefined"
  >
    <slot />
  </div>
</template>
