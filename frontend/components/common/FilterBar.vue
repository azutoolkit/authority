<script setup lang="ts">
import { X } from 'lucide-vue-next'

/** The filters of a list in one row. Pressing Enter in a field applies them. */
defineProps<{ filtered: boolean; label: string }>()
defineEmits<{ apply: []; reset: [] }>()
</script>

<template>
  <form class="flex flex-wrap items-end gap-3 rounded-lg border bg-card p-4" role="search" :aria-label="label" @submit.prevent="$emit('apply')">
    <slot />
    <div class="flex gap-2">
      <Button type="submit" variant="secondary">Apply</Button>
      <Button v-if="filtered" type="button" variant="ghost" @click="$emit('reset')"><X /> Clear</Button>
    </div>
  </form>
</template>
