<script setup lang="ts">
import type { Component } from 'vue'

defineProps<{ label: string; value: number | null; note?: string; icon: Component; to: string }>()
</script>

<template>
  <NuxtLink :to="to" class="group block rounded-lg outline-none focus-visible:ring-2 focus-visible:ring-ring">
    <Card class="h-full gap-2 py-4 transition-colors group-hover:border-input">
      <p class="flex items-center gap-2 px-5 text-sm font-medium text-muted-foreground"><component :is="icon" class="size-4" aria-hidden="true" /> {{ label }}</p>
      <Skeleton v-if="value === null" class="mx-5 h-8 w-20" />
      <p v-else class="px-5 text-2xl font-semibold tabular-nums">{{ formatNumber(value) }}</p>
      <p class="min-h-4 px-5 text-xs text-muted-foreground">{{ note }}</p>
    </Card>
  </NuxtLink>
</template>
