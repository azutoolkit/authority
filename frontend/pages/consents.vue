<script setup lang="ts">
import type { Consent } from '~/types/api'

useHead({ title: 'Permissions' })
const session = useSessionStore()
const api = useApi()
const list = reactive(useList(['user_id', 'client_id'] as const, (filter) => api.consents.list(filter)))
const { run } = useAction()

async function revoke(consent: Consent) {
  if (await run(() => api.consents.revoke(consent.id), { failed: 'Could not take it back', done: 'Permission taken back' })) list.replace(consent.id, null)
}
</script>

<template>
  <PageHeader title="Permissions" description="Which applications people allowed to use their account, and for what." />
  <ClosedPage v-if="!session.isViewer" />
  <template v-else>
    <FailureNote :message="list.error" @retry="list.load()" />
    <ConsentTable v-if="!list.error || list.items.length" :consents="list.items" :loading="list.loading" :can-revoke="session.isAdmin" @revoke="revoke" />
    <Pagination :shown="list.items.length" :more="!!list.cursor" :loading="list.loading" noun="permission" @more="list.load(true)" />
  </template>
</template>
