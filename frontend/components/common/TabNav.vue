<script setup lang="ts" generic="T extends string">
/** Tabs that scroll sideways where there is no room for them. */
const tab = defineModel<T>({ required: true })
defineProps<{ tabs: { id: T; label: string }[]; label: string }>()
</script>

<template>
  <Tabs :model-value="tab" class="space-y-6" @update:model-value="(value) => (tab = value as T)">
    <div class="-mx-4 overflow-x-auto px-4 py-1 md:mx-0 md:px-0"><TabsList :aria-label="label"><TabsTrigger v-for="entry in tabs" :key="entry.id" :value="entry.id">{{ entry.label }}</TabsTrigger></TabsList></div>
    <TabsContent v-for="entry in tabs" :key="entry.id" :value="entry.id" class="space-y-6 outline-none"><slot :name="entry.id" /></TabsContent>
  </Tabs>
</template>
