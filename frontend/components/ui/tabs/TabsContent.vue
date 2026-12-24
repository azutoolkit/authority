<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { TabsContent, useForwardProps, type TabsContentProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<TabsContentProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <TabsContent v-bind="forwarded" :class="cn('flex-1 outline-none', props.class)"><slot /></TabsContent>
</template>
