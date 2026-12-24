<script setup lang="ts">
/** A label, a field and what is wrong with it, tied together for screen readers: spread `field` on the control. */
const props = defineProps<{ id: string; label: string; help?: string; error?: string }>()
const field = computed(() => ({
  id: props.id,
  'aria-invalid': props.error ? true : undefined,
  'aria-describedby': [props.help && `${props.id}-help`, props.error && `${props.id}-error`].filter(Boolean).join(' ') || undefined,
}))
</script>

<template>
  <div class="min-w-0 space-y-1.5">
    <Label :for="id">{{ label }}</Label>
    <slot :field="field" />
    <p v-if="help" :id="`${id}-help`" class="text-xs text-muted-foreground">{{ help }}</p>
    <p v-if="error" :id="`${id}-error`" class="text-xs text-danger" role="alert">{{ label }} {{ error }}</p>
  </div>
</template>
