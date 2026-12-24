<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { SliderRange, SliderRoot, SliderThumb, SliderTrack, useForwardPropsEmits, type SliderRootEmits, type SliderRootProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<SliderRootProps & { class?: HTMLAttributes['class']; label?: string }>()
const emits = defineEmits<SliderRootEmits>()
const forwarded = useForwardPropsEmits(reactiveOmit(props, 'class', 'label'), emits)
</script>

<template>
  <SliderRoot v-bind="forwarded" :class="cn('relative flex w-full touch-none select-none items-center data-[disabled]:opacity-50', props.class)">
    <SliderTrack class="relative h-1.5 w-full grow overflow-hidden rounded-full bg-secondary">
      <SliderRange class="absolute h-full bg-foreground/70" />
    </SliderTrack>
    <SliderThumb
      v-for="(_, i) in modelValue ?? defaultValue ?? [0]"
      :key="i"
      :aria-label="label"
      class="block size-4 rounded-full border border-foreground/70 bg-background outline-none transition-colors hover:bg-accent focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:ring-offset-background disabled:pointer-events-none"
    />
  </SliderRoot>
</template>
