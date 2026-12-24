<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { ToggleGroupItem, useForwardProps, type ToggleGroupItemProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<ToggleGroupItemProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <ToggleGroupItem v-bind="forwarded" :class="cn('inline-flex h-7 items-center justify-center rounded-md px-2.5 text-xs font-medium text-muted-foreground transition-colors outline-none hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring data-[state=on]:bg-background data-[state=on]:text-foreground', props.class)"><slot /></ToggleGroupItem>
</template>
