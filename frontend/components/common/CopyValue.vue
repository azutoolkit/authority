<script setup lang="ts">
import { Copy } from 'lucide-vue-next'

defineProps<{ value: string; what: string }>()
const copy = useCopy()
</script>

<template>
  <span class="flex min-w-0 items-center gap-1">
    <code class="min-w-0 break-all font-mono text-xs">{{ value }}</code>
    <Button variant="ghost" size="icon-sm" class="-my-1 text-muted-foreground" :aria-label="`Copy ${what}`" @click="copy(value, what)"><Copy /></Button>
  </span>
</template>
