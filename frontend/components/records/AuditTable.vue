<script setup lang="ts">
import { ScrollText } from 'lucide-vue-next'
import type { AuditEvent } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

withDefaults(defineProps<{ events: AuditEvent[]; loading?: boolean; empty?: string }>(), { empty: 'No events' })
const now = useClock()
const COLUMNS: Column[] = [
  { key: 'time', label: 'Time', class: 'whitespace-nowrap' },
  { key: 'action', label: 'Action', class: 'whitespace-nowrap' },
  { key: 'actor', label: 'Who' },
  { key: 'target', label: 'What' },
  { key: 'outcome', label: 'Outcome' },
  { key: 'more', label: 'Details', hidden: true, class: 'text-right' },
]
const open = ref<AuditEvent | null>(null)
const page = (type: string | null, id: string | null) => (id && type === 'user' ? `/users/${id}` : id && type === 'client' ? `/clients/${id}` : null)
</script>

<template>
  <DataTable :columns="COLUMNS" :rows="events" :loading="loading" label="Audit events" :empty="empty" :empty-icon="ScrollText">
    <template #cell-time="{ row }"><time class="text-muted-foreground" :datetime="row.created_at ?? undefined" :title="formatDateTime(row.created_at)">{{ formatRelative(row.created_at, now) }}</time></template>
    <template #cell-action="{ row }"><span class="font-mono text-xs">{{ row.action }}</span></template>
    <template #cell-actor="{ row }"><span class="whitespace-nowrap">{{ row.actor_name ?? row.actor_type }}</span><span v-if="row.agent_name" class="block whitespace-nowrap text-xs text-muted-foreground">through {{ row.agent_name }}</span></template>
    <template #cell-target="{ row }">
      <NuxtLink v-if="page(row.target_type, row.target_id)" :to="page(row.target_type, row.target_id)!" class="whitespace-nowrap underline decoration-muted-foreground/50 underline-offset-4 hover:decoration-foreground">{{ row.target_name ?? row.target_id }}</NuxtLink>
      <span v-else class="whitespace-nowrap">{{ row.target_name ?? row.target_id ?? '–' }}</span>
    </template>
    <template #cell-outcome="{ row }"><StatusBadge :status="row.outcome" /></template>
    <template #cell-more="{ row }"><Button size="sm" variant="ghost" :aria-label="`Details of ${row.action}`" @click="open = row">Details</Button></template>
  </DataTable>

  <Sheet :open="open !== null" @update:open="(value) => !value && (open = null)">
    <SheetContent class="overflow-y-auto p-6">
      <SheetHeader><SheetTitle class="font-mono text-base">{{ open?.action }}</SheetTitle><SheetDescription>{{ formatDateTime(open?.created_at) }}</SheetDescription></SheetHeader>
      <FactList
        v-if="open" :facts="[
          { key: 'outcome', label: 'Outcome' },
          { key: 'actor', label: 'Who', value: open.actor_name ?? open.actor_type },
          ...(open.agent_name ? [{ key: 'agent', label: 'Through the agent', value: open.agent_name }] : []),
          { key: 'target', label: 'What', value: [open.target_type, open.target_name ?? open.target_id].filter(Boolean).join(' ') },
          { key: 'ip', label: 'Address', value: open.ip },
          { key: 'request', label: 'Request', value: open.request_id },
        ]"
      >
        <template #outcome><StatusBadge :status="open.outcome" /></template>
      </FactList>
      <div v-if="open?.detail" class="space-y-1.5">
        <h3 class="text-sm font-medium">What was recorded</h3>
        <pre class="overflow-x-auto whitespace-pre-wrap break-all rounded-lg border bg-muted p-3 font-mono text-xs">{{ JSON.stringify(open.detail, null, 2) }}</pre>
      </div>
    </SheetContent>
  </Sheet>
</template>
