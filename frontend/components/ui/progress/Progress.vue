<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { ProgressIndicator, ProgressRoot, type ProgressRootProps } from 'reka-ui'
import { cn } from '~/utils/cn'

const props = withDefaults(defineProps<ProgressRootProps & { class?: HTMLAttributes['class']; indicatorClass?: HTMLAttributes['class'] }>(), { modelValue: 0 })
</script>

<template>
  <ProgressRoot :model-value="modelValue" :max="max" :class="cn('relative h-2 w-full overflow-hidden rounded-full bg-secondary', props.class)">
    <ProgressIndicator :class="cn('h-full w-full flex-1 bg-foreground/70', props.indicatorClass)" :style="`transform: translateX(-${100 - (modelValue ?? 0)}%)`" />
  </ProgressRoot>
</template>
