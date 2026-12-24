<script setup lang="ts">
import type { AgentRequest } from '~/types/api'

/** The account or application a request is about; its id when there is no such record any more. */
const props = defineProps<{ request: AgentRequest }>()
const page = computed(() => props.request.target && `/${props.request.tool.startsWith('users_') ? 'users' : 'clients'}/${props.request.target.id}`)
</script>

<template>
  <NuxtLink v-if="page" :to="page" class="underline decoration-muted-foreground/50 underline-offset-4 hover:decoration-foreground">{{ request.target!.name }}</NuxtLink>
  <span v-else>{{ request.arguments.id ?? request.arguments.email ?? '–' }}</span>
</template>
