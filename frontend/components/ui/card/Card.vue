<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { cn } from '~/utils/cn'

const props = defineProps<{ class?: HTMLAttributes['class'] }>()
</script>

<template>
  <div :class="cn('app-glass text-card-foreground flex flex-col gap-4 rounded-lg py-5', props.class)"><slot /></div>
</template>
