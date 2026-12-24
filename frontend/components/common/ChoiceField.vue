<script setup lang="ts">
/** A labelled choice for a filter. An empty value means any. */
const props = defineProps<{ id: string; label: string; modelValue: string; options: { value: string; label: string }[]; any?: string; class?: string }>()
const emit = defineEmits<{ 'update:modelValue': [value: string] }>()
const ANY = 'any'
const shown = computed(() => props.modelValue || ANY)
</script>

<template>
  <div class="space-y-1.5">
    <Label :for="id">{{ label }}</Label>
    <Select :model-value="shown" @update:model-value="(v) => emit('update:modelValue', v === ANY ? '' : String(v))">
      <SelectTrigger :id="id" :class="props.class ?? 'w-36'"><SelectValue /></SelectTrigger>
      <SelectContent>
        <SelectItem v-if="any" :value="ANY">{{ any }}</SelectItem>
        <SelectItem v-for="option in options" :key="option.value" :value="option.value">{{ option.label }}</SelectItem>
      </SelectContent>
    </Select>
  </div>
</template>
