<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { SelectContent, SelectPortal, SelectViewport, useForwardPropsEmits, type SelectContentEmits, type SelectContentProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = withDefaults(defineProps<SelectContentProps & { class?: HTMLAttributes['class'] }>(), { position: 'popper', sideOffset: 4 })
const emits = defineEmits<SelectContentEmits>()
const forwarded = useForwardPropsEmits(reactiveOmit(props, 'class'), emits)
</script>

<template>
  <SelectPortal>
    <SelectContent v-bind="forwarded" :class="cn('app-glass z-50 max-h-72 min-w-[8rem] overflow-hidden rounded-lg animate-in fade-in-0', position === 'popper' && 'w-[var(--reka-select-trigger-width)]', props.class)">
      <SelectViewport class="p-1"><slot /></SelectViewport>
    </SelectContent>
  </SelectPortal>
</template>
