<script setup lang="ts">
import { AppWindow, Fingerprint, MonitorSmartphone, Users } from 'lucide-vue-next'

useHead({ title: 'Overview' })
const api = useApi()
const { data: overview, loading, error, load } = useLoad(() => api.overview())
useIntervalFn(() => document.visibilityState === 'visible' && load(), 30_000)

const people = computed(() => {
  const o = overview.value
  if (!o) return undefined
  return [o.locked_users && `${o.locked_users} locked`, o.disabled_users && `${o.disabled_users} disabled`, `${o.two_factor_users} with a second factor`].filter(Boolean).join(' · ')
})
</script>

<template>
  <PageHeader title="Overview" description="Who uses this server, and how signing in goes." />
  <FailureNote :message="error" @retry="load" />
  <div class="grid grid-cols-2 gap-3 sm:gap-4 xl:grid-cols-4">
    <StatTile label="Users" :value="overview?.users ?? null" :note="people" :icon="Users" to="/users" />
    <StatTile label="Applications" :value="overview?.clients ?? null" :icon="AppWindow" to="/clients" />
    <StatTile label="Sessions" :value="overview?.sessions ?? null" note="signed in right now" :icon="MonitorSmartphone" to="/sessions" />
    <StatTile label="Permissions" :value="overview?.consents ?? null" note="given to applications" :icon="Fingerprint" to="/consents" />
  </div>
  <SignInChart v-if="overview" :days="overview.sign_ins" />
  <Skeleton v-else class="h-64 w-full" />
  <section class="space-y-3" aria-labelledby="recent">
    <div class="flex items-center justify-between gap-3">
      <h2 id="recent" class="text-base font-semibold">Changes and refusals</h2>
      <Button as-child variant="link" size="sm"><NuxtLink to="/audit">Whole audit log</NuxtLink></Button>
    </div>
    <AuditTable :events="overview?.recent ?? []" :loading="loading" empty="Nothing has happened yet" />
  </section>
</template>
