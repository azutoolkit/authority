<script setup lang="ts">
/** How much of a list is shown, and the rest of it. */
defineProps<{ shown: number; more: boolean; loading?: boolean; noun: string }>()
defineEmits<{ more: [] }>()
</script>

<template>
  <div v-if="shown" class="flex flex-wrap items-center justify-between gap-3 text-xs text-muted-foreground">
    <p role="status">{{ more ? `The newest ${plural(shown, noun)}` : plural(shown, noun) }}</p>
    <Button v-if="more" variant="outline" size="sm" :disabled="loading" @click="$emit('more')">Load more</Button>
  </div>
</template>
