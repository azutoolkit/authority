<script setup lang="ts">
import type { Setting } from '~/types/api'

useHead({ title: 'Settings' })
const session = useSessionStore()
const api = useApi()
const { data: settings, error, load } = useLoad(() => api.settings.list())
const groups = computed(() => [...new Set((settings.value ?? []).map((setting) => setting.group))])

const TABS = [{ id: 'rules', label: 'Rules' }, { id: 'providers', label: 'Sign-in providers' }, { id: 'keys', label: 'Signing keys' }] as const
const tab = useTab(() => TABS.map(({ id }) => id))
const put = (saved: Setting) => (settings.value = (settings.value ?? []).map((setting) => (setting.name === saved.name ? saved : setting)))
</script>

<template>
  <PageHeader title="Settings" description="A change applies within seconds, without a restart." />
  <ClosedPage v-if="!session.isViewer" />
  <TabNav v-else v-model="tab" :tabs="[...TABS]" label="Settings">
    <template #rules>
      <FailureNote :message="error" @retry="load" />
      <Skeleton v-if="!settings && !error" class="h-64 w-full" />
      <Card v-for="group in groups" :key="group">
        <CardHeader><CardTitle>{{ group }}</CardTitle></CardHeader>
        <CardContent><SettingRow v-for="setting in settings!.filter((entry) => entry.group === group)" :key="setting.name" :setting="setting" :readonly="!session.isAdmin" @saved="put" /></CardContent>
      </Card>
    </template>
    <template #providers><ProviderList /></template>
    <template #keys><SigningKeys /></template>
  </TabNav>
</template>
