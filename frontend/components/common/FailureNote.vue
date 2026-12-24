<script setup lang="ts">
/** What could not be read, with a way to try again. */
defineProps<{ message: string | null }>()
defineEmits<{ retry: [] }>()
</script>

<template>
  <div v-if="message" class="flex flex-wrap items-center gap-3 rounded-lg border border-danger/40 bg-danger/10 p-3 text-sm" role="alert">
    <span class="min-w-0 flex-1">{{ message }}</span>
    <Button size="sm" variant="outline" @click="$emit('retry')">Try again</Button>
  </div>
</template>
