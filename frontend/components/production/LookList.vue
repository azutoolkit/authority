<script setup lang="ts">
import { Activity } from 'lucide-vue-next'
import type { Column } from '~/components/common/DataTable.vue'

const looks = useDashboardRequestsStore()
const now = useClock()
onMounted(() => looks.load())
// Somebody else may decide, and what was approved ends by itself
useIntervalFn(() => looks.load(), 5_000)
const COLUMNS: Column[] = [
  { key: 'asked', label: 'Asked', class: 'whitespace-nowrap' },
  { key: 'who', label: 'Who', class: 'whitespace-nowrap' },
  { key: 'target', label: 'Deployment', class: 'whitespace-nowrap' },
  { key: 'reason', label: 'Why' },
  { key: 'status', label: 'Outcome' },
  { key: 'by', label: 'Decided by' },
]
</script>

<template>
  <FailureNote :message="looks.error" @retry="looks.load()" />
  <section class="space-y-3" aria-labelledby="open-looks">
    <h2 id="open-looks" class="text-base font-semibold">Waiting or let in</h2>
    <div v-if="looks.open.length" class="grid gap-4 lg:grid-cols-2">
      <LookCard v-for="request in looks.open" :key="request.id" :request="request" @decided="looks.load()" />
    </div>
    <EmptyState v-else-if="!looks.error" :icon="Activity" title="Nobody looks at production" description="Someone asks with “azu connect --dashboard”. Those who may approve get a mail and find the request here." />
  </section>
  <section v-if="looks.past.length" class="space-y-3" aria-labelledby="past-looks">
    <h2 id="past-looks" class="text-base font-semibold">Before</h2>
    <DataTable :columns="COLUMNS" :rows="looks.past" label="Past requests" empty="No requests yet">
      <template #cell-asked="{ row }"><time class="text-muted-foreground" :datetime="row.asked_at" :title="formatDateTime(row.asked_at)">{{ formatRelative(row.asked_at, now) }}</time></template>
      <template #cell-who="{ row }">{{ row.user.name }}</template>
      <template #cell-target="{ row }">{{ row.target.name }}</template>
      <template #cell-reason="{ row }"><span class="block max-w-72 break-words">{{ row.reason }}</span><span v-if="row.ticket" class="block max-w-72 break-words text-xs text-muted-foreground">{{ row.ticket }}</span></template>
      <template #cell-status="{ row }"><StatusBadge :status="row.status" /><span v-if="row.note" class="mt-1 block max-w-64 break-words text-xs text-muted-foreground">{{ row.note }}</span></template>
      <template #cell-by="{ row }">{{ row.decided_by?.name ?? '–' }}</template>
    </DataTable>
  </section>
</template>
