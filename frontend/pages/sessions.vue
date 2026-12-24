<script setup lang="ts">
import type { Session } from '~/types/api'

useHead({ title: 'Sessions' })
const session = useSessionStore()
const api = useApi()
const list = reactive(useList(['user_id'] as const, (filter) => api.sessions.list(filter)))
const { run } = useAction()

async function end(ended: Session) {
  if (await run(() => api.sessions.end(ended.id), { failed: 'Could not end the session', done: 'Session ended' })) list.replace(ended.id, null)
}
</script>

<template>
  <PageHeader title="Sessions" description="Who is signed in, and where." />
  <ClosedPage v-if="!session.isViewer" />
  <template v-else>
    <FailureNote :message="list.error" @retry="list.load()" />
    <SessionTable v-if="!list.error || list.items.length" :sessions="list.items" :loading="list.loading" person :can-end="session.isAdmin" @end="end" />
    <Pagination :shown="list.items.length" :more="!!list.cursor" :loading="list.loading" noun="session" @more="list.load(true)" />
  </template>
</template>
