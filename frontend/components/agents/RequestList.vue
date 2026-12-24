<script setup lang="ts">
import { Bot } from 'lucide-vue-next'
import type { Column } from '~/components/common/DataTable.vue'

const session = useSessionStore()
const requests = useRequestsStore()
const now = useClock()
// Someone else may decide, and an allowed change takes a moment
useIntervalFn(() => requests.load(), 5_000)
const COLUMNS: Column[] = [
  { key: 'decided', label: 'When', class: 'whitespace-nowrap' },
  { key: 'tool', label: 'Change', class: 'whitespace-nowrap' },
  { key: 'target', label: 'About' },
  { key: 'agent', label: 'Asked by' },
  { key: 'status', label: 'Outcome' },
  { key: 'by', label: 'Decided by' },
]
</script>

<template>
  <FailureNote :message="requests.error" @retry="requests.load()" />
  <section class="space-y-3" aria-labelledby="open-requests">
    <h2 id="open-requests" class="text-base font-semibold">Waiting for a person</h2>
    <div v-if="requests.open.length" class="grid gap-4 lg:grid-cols-2">
      <RequestCard v-for="request in requests.open" :key="request.id" :request="request" :can-decide="session.isAdmin" @decided="requests.load()" />
    </div>
    <EmptyState v-else-if="!requests.error" :icon="Bot" title="Nothing waits" description="A change an agent asks for shows up here. Nothing happens until an administrator allows it." />
  </section>
  <section v-if="requests.past.length" class="space-y-3" aria-labelledby="past-requests">
    <h2 id="past-requests" class="text-base font-semibold">Before</h2>
    <DataTable :columns="COLUMNS" :rows="requests.past" label="Past requests" empty="No requests yet">
      <template #cell-decided="{ row }"><time class="text-muted-foreground" :datetime="row.decided_at ?? row.asked_at" :title="formatDateTime(row.decided_at ?? row.asked_at)">{{ formatRelative(row.decided_at ?? row.asked_at, now) }}</time></template>
      <template #cell-tool="{ row }">{{ toolName(row.tool) }}</template>
      <template #cell-target="{ row }"><RequestTarget :request="row" /></template>
      <template #cell-agent="{ row }"><span class="whitespace-nowrap">{{ row.agent }}</span><span class="block text-xs text-muted-foreground">for {{ row.user?.name ?? 'someone who is gone' }}</span></template>
      <template #cell-status="{ row }"><StatusBadge :status="row.status" /><span v-if="row.note || row.error" class="mt-1 block max-w-64 break-words text-xs text-muted-foreground">{{ row.note ?? row.error }}</span></template>
      <template #cell-by="{ row }">{{ row.decided_by?.name ?? '–' }}</template>
    </DataTable>
  </section>
</template>
