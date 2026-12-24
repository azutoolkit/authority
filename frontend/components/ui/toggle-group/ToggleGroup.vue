<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { ToggleGroupRoot, useForwardPropsEmits, type ToggleGroupRootEmits, type ToggleGroupRootProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<ToggleGroupRootProps & { class?: HTMLAttributes['class'] }>()
const emits = defineEmits<ToggleGroupRootEmits>()
const forwarded = useForwardPropsEmits(reactiveOmit(props, 'class'), emits)
</script>

<template>
  <ToggleGroupRoot v-bind="forwarded" :class="cn('inline-flex items-center rounded-lg bg-muted p-0.5', props.class)"><slot /></ToggleGroupRoot>
</template>
