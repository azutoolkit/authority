<script setup lang="ts">
import { AppWindow, Plus } from 'lucide-vue-next'
import type { Column } from '~/components/common/DataTable.vue'

useHead({ title: 'Applications' })
const session = useSessionStore()
const now = useClock()
const api = useApi()
const list = reactive(useList(['q', 'status'] as const, (filter) => api.clients.list(filter)))
const COLUMNS: Column[] = [
  { key: 'name', label: 'Application' },
  { key: 'does', label: 'May' },
  { key: 'secret', label: 'Secret' },
  { key: 'status', label: 'Status' },
  { key: 'created', label: 'Registered', class: 'whitespace-nowrap' },
]
</script>

<template>
  <PageHeader title="Applications" description="What people may sign in to with their account here.">
    <Button v-if="session.isAdmin" as-child><NuxtLink to="/clients/new"><Plus /> Register</NuxtLink></Button>
  </PageHeader>
  <ClosedPage v-if="!session.isViewer" />
  <template v-else>
    <FilterBar label="Filter applications" :filtered="list.filtered" @apply="list.apply" @reset="list.reset">
      <div class="min-w-48 flex-1 space-y-1.5 sm:max-w-xs"><Label for="clients-q">Name or client id</Label><Input id="clients-q" v-model="list.form.q" type="search" /></div>
      <ChoiceField id="clients-status" v-model="list.form.status" label="Status" any="Any" :options="[{ value: 'enabled', label: 'enabled' }, { value: 'disabled', label: 'disabled' }]" />
    </FilterBar>
    <FailureNote :message="list.error" @retry="list.load()" />
    <DataTable v-if="!list.error || list.items.length" :columns="COLUMNS" :rows="list.items" :loading="list.loading" label="Applications" :empty="list.filtered ? 'No application matches' : 'No applications yet'" :empty-help="list.filtered ? undefined : 'Register one to get its client id and secret.'" :empty-icon="AppWindow">
      <template #cell-name="{ row }">
        <NuxtLink :to="`/clients/${row.id}`" class="font-medium underline decoration-transparent underline-offset-4 hover:decoration-foreground">{{ row.name }}</NuxtLink>
        <span class="block font-mono text-xs text-muted-foreground">{{ row.id }}</span>
      </template>
      <template #cell-does="{ row }"><span class="flex flex-wrap gap-1"><Badge v-for="grant in row.grant_types" :key="grant" variant="muted">{{ grantLabel(grant) }}</Badge></span></template>
      <template #cell-secret="{ row }"><span :class="row.confidential ? '' : 'text-muted-foreground'">{{ row.confidential ? 'yes' : 'none' }}</span></template>
      <template #cell-status="{ row }"><StatusBadge :status="row.enabled ? 'enabled' : 'disabled'" /></template>
      <template #cell-created="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.created_at)">{{ formatRelative(row.created_at, now) }}</span></template>
    </DataTable>
    <Pagination :shown="list.items.length" :more="!!list.cursor" :loading="list.loading" noun="application" @more="list.load(true)" />
  </template>
</template>
