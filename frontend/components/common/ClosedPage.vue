<script setup lang="ts">
import { Lock } from 'lucide-vue-next'

/** What someone sees who opens a page above their role. */
defineProps<{ needs?: string }>()
</script>

<template>
  <EmptyState :icon="Lock" title="Your role does not open this page" :description="`It needs the role ${needs ?? 'viewer'} or a higher one. An administrator can change yours.`">
    <Button as-child variant="outline"><NuxtLink to="/account">Go to your account</NuxtLink></Button>
  </EmptyState>
</template>
