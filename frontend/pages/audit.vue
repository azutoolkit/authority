<script setup lang="ts">
import { Download } from 'lucide-vue-next'
import { AUDIT_ACTIONS, AUDIT_FIELDS, auditFilter } from '~/utils/audit'

useHead({ title: 'Audit log' })
const session = useSessionStore()
const api = useApi()
const list = reactive(useList(AUDIT_FIELDS, ({ cursor, limit, ...filter }) => api.audit.list({ ...auditFilter(filter), cursor, limit })))
const exportUrl = (format: 'csv' | 'json') => api.audit.exportUrl(auditFilter(list.filter), format)
const actions = computed(() => {
  const chosen = list.form.action
  return chosen && !AUDIT_ACTIONS.some(({ value }) => value === chosen) ? [...AUDIT_ACTIONS, { value: chosen, label: chosen }] : AUDIT_ACTIONS
})
const OUTCOMES = ['ok', 'refused', 'failed', 'pending'].map((value) => ({ value, label: value }))
</script>

<template>
  <PageHeader title="Audit log" description="Every change of who may do what, and every sign-in.">
    <template v-if="session.isAdmin">
      <Button as="a" variant="outline" :href="exportUrl('csv')" download><Download /> CSV</Button>
      <Button as="a" variant="outline" :href="exportUrl('json')" download><Download /> JSON</Button>
    </template>
  </PageHeader>
  <ClosedPage v-if="!session.isViewer" />
  <template v-else>
    <FilterBar label="Filter the audit log" :filtered="list.filtered" @apply="list.apply" @reset="list.reset">
      <div class="min-w-48 flex-1 space-y-1.5 sm:max-w-xs"><Label for="audit-q">Name or address</Label><Input id="audit-q" v-model="list.form.q" type="search" /></div>
      <ChoiceField id="audit-action" v-model="list.form.action" label="About" any="Everything" class="w-48" :options="actions" />
      <ChoiceField id="audit-outcome" v-model="list.form.outcome" label="Outcome" any="Any" :options="OUTCOMES" />
      <div class="space-y-1.5"><Label for="audit-since">From</Label><Input id="audit-since" v-model="list.form.since" type="date" class="w-40" /></div>
      <div class="space-y-1.5"><Label for="audit-until">To</Label><Input id="audit-until" v-model="list.form.until" type="date" class="w-40" /></div>
    </FilterBar>
    <p v-if="list.filter.target_id || list.filter.actor_id" class="text-sm text-muted-foreground">Only events {{ list.filter.target_id ? 'about' : 'by' }} <span class="font-mono text-xs text-foreground">{{ list.filter.target_id ?? list.filter.actor_id }}</span>.</p>
    <FailureNote :message="list.error" @retry="list.load()" />
    <AuditTable v-if="!list.error || list.items.length" :events="list.items" :loading="list.loading" :empty="list.filtered ? 'No event matches' : 'No events yet'" />
    <Pagination :shown="list.items.length" :more="!!list.cursor" :loading="list.loading" noun="event" @more="list.load(true)" />
  </template>
</template>
