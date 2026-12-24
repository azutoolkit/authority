<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { cn } from '~/utils/cn'

const props = defineProps<{ class?: HTMLAttributes['class'] }>()
</script>

<template>
  <tr :class="cn('border-b transition-colors hover:bg-muted/40 data-[state=selected]:bg-accent/60', props.class)"><slot /></tr>
</template>
