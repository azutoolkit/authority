<script setup lang="ts">
import { ShieldAlert } from 'lucide-vue-next'
import type { Consent, Session } from '~/types/api'

useHead({ title: 'Your account' })
const session = useSessionStore()
const api = useApi()
const TABS = [{ id: 'profile', label: 'Profile' }, { id: 'security', label: 'Security' }, { id: 'sessions', label: 'Sessions' }, { id: 'applications', label: 'Applications' }] as const
const shown = computed(() => (session.enrolling ? TABS.filter(({ id }) => id === 'security') : [...TABS]))
const tab = useTab(() => shown.value.map(({ id }) => id))

const { data: sessions, loading: readingSessions, load: loadSessions } = useLoad(() => api.me.sessions(), { immediate: false })
const { data: consents, loading: readingConsents, load: loadConsents } = useLoad(() => api.me.consents(), { immediate: false })
watch(tab, (open) => {
  if (open === 'sessions') void loadSessions()
  if (open === 'applications') void loadConsents()
}, { immediate: true })

const { busy, run } = useAction()
async function end(ended: Session) {
  await run(() => api.me.endSession(ended.id), { failed: 'Could not end the session', done: 'Signed out there' })
  await loadSessions()
}
async function endOthers() {
  await run(() => api.me.endOtherSessions(), { failed: 'Could not sign out', done: 'Signed out everywhere else' })
  await loadSessions()
}
async function revoke(consent: Consent) {
  await run(() => api.me.revokeConsent(consent.id), { failed: 'Could not take it back', done: `${consent.client.name} lost its access` })
  await loadConsents()
}
</script>

<template>
  <PageHeader title="Your account" :description="session.me!.user.email" />
  <p v-if="session.enrolling" class="flex items-start gap-2 rounded-lg border border-warning/40 bg-warning/10 p-3 text-sm" role="note">
    <ShieldAlert class="mt-0.5 size-4 shrink-0 text-warning" aria-hidden="true" /> This server asks a second factor of everyone who uses the console. Set yours up to go on.
  </p>
  <TabNav v-model="tab" :tabs="shown" label="Your account">
    <template #profile><ProfileCard /></template>
    <template #security><TwoFactorCard /><PasswordCard /><IdentityCard v-if="!session.enrolling" /></template>
    <template #sessions>
      <div class="flex flex-wrap items-center justify-between gap-3">
        <p class="text-sm text-muted-foreground">Where you are signed in. End what you do not know, and change your password.</p>
        <ConfirmButton v-if="(sessions?.length ?? 0) > 1" :disabled="busy" title="Sign out everywhere else?" description="Every session but this one ends." action="Sign out" @confirm="endOthers">Sign out everywhere else</ConfirmButton>
      </div>
      <SessionTable :sessions="sessions ?? []" :loading="readingSessions" can-end @end="end" />
    </template>
    <template #applications>
      <p class="text-sm text-muted-foreground">Applications you allowed to use your account. One you take the permission from has to ask again.</p>
      <ConsentTable :consents="consents ?? []" :loading="readingConsents" hide="user" plain can-revoke empty="You have not allowed any application" @revoke="revoke" />
    </template>
  </TabNav>
</template>
