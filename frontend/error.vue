<script setup lang="ts">
import type { NuxtError } from '#app'

const props = defineProps<{ error: NuxtError }>()
const missing = computed(() => props.error.statusCode === 404)
useHead({ title: () => (missing.value ? 'Not found' : 'Something went wrong') })
</script>

<template>
  <main class="flex min-h-dvh flex-col items-center justify-center gap-4 bg-background p-6 text-center text-foreground">
    <BrandMark class="size-10" />
    <h1 class="text-xl font-semibold">{{ missing ? 'There is no such page' : 'Something went wrong' }}</h1>
    <p v-if="!missing" class="max-w-prose text-sm text-muted-foreground">{{ error.message }}</p>
    <Button @click="clearError({ redirect: '/' })">Go to the start</Button>
  </main>
</template>
