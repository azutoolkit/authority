<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import ScrollRegion from '~/components/common/ScrollRegion.vue'
import { cn } from '~/utils/cn'

const props = defineProps<{ class?: HTMLAttributes['class'] }>()
</script>

<template>
  <!-- A table wider than its place scrolls sideways inside this wrapper, which the keyboard can then reach. -->
  <ScrollRegion label="Table, scrolls sideways" class="relative w-full overflow-x-auto">
    <table :class="cn('w-full caption-bottom text-sm', props.class)"><slot /></table>
  </ScrollRegion>
</template>
