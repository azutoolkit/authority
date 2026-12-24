<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { ScrollAreaCorner, ScrollAreaRoot, ScrollAreaScrollbar, ScrollAreaThumb, ScrollAreaViewport, type ScrollAreaRootProps } from 'reka-ui'
import { cn } from '~/utils/cn'

const props = defineProps<ScrollAreaRootProps & { class?: HTMLAttributes['class'] }>()
</script>

<template>
  <ScrollAreaRoot :type="type" :class="cn('relative overflow-hidden', props.class)">
    <ScrollAreaViewport class="size-full rounded-[inherit]"><slot /></ScrollAreaViewport>
    <ScrollAreaScrollbar orientation="vertical" class="flex w-2.5 touch-none select-none border-l border-l-transparent p-px transition-colors">
      <ScrollAreaThumb class="relative flex-1 rounded-full bg-border" />
    </ScrollAreaScrollbar>
    <ScrollAreaScrollbar orientation="horizontal" class="flex h-2.5 touch-none select-none flex-col border-t border-t-transparent p-px transition-colors">
      <ScrollAreaThumb class="relative flex-1 rounded-full bg-border" />
    </ScrollAreaScrollbar>
    <ScrollAreaCorner />
  </ScrollAreaRoot>
</template>
