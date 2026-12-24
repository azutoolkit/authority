<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { TabsList, useForwardProps, type TabsListProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<TabsListProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <TabsList v-bind="forwarded" :class="cn('inline-flex h-9 w-fit items-center justify-center rounded-lg bg-muted p-[3px] text-muted-foreground', props.class)"><slot /></TabsList>
</template>
