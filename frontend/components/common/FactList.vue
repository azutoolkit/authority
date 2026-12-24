<script setup lang="ts">
/** Names and values of a record; a slot named after `key` replaces the plain text. */
defineProps<{ facts: { key: string; label: string; value?: string | null }[] }>()
</script>

<template>
  <dl class="grid gap-x-6 gap-y-1 text-sm sm:gap-y-3 sm:grid-cols-[10rem_minmax(0,1fr)]">
    <template v-for="fact in facts" :key="fact.key">
      <dt class="text-muted-foreground sm:py-0.5">{{ fact.label }}</dt>
      <dd class="mb-2 min-w-0 break-words sm:mb-0 sm:py-0.5"><slot :name="fact.key">{{ fact.value || '–' }}</slot></dd>
    </template>
  </dl>
</template>
