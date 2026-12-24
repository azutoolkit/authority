<script setup lang="ts">
import { MonitorSmartphone } from 'lucide-vue-next'
import type { Session } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

/** Where people are signed in. `person` adds whose session it is. */
const props = defineProps<{ sessions: Session[]; loading?: boolean; person?: boolean; canEnd: boolean; empty?: string }>()
defineEmits<{ end: [session: Session] }>()
const now = useClock()
const columns = computed<Column[]>(() => [
  ...(props.person ? [{ key: 'user', label: 'Who' }] : []),
  { key: 'browser', label: 'Browser' },
  { key: 'methods', label: 'Signed in with', class: 'whitespace-nowrap' },
  { key: 'seen', label: 'Last seen', class: 'whitespace-nowrap' },
  { key: 'expires', label: 'Ends', class: 'whitespace-nowrap' },
  { key: 'actions', label: 'Actions', hidden: true, class: 'text-right' },
])
</script>

<template>
  <DataTable :columns="columns" :rows="sessions" :loading="loading" label="Sessions" :empty="empty ?? 'Nobody is signed in'" :empty-icon="MonitorSmartphone">
    <template #cell-user="{ row }"><NuxtLink :to="`/users/${row.user.id}`" class="whitespace-nowrap underline decoration-muted-foreground/50 underline-offset-4 hover:decoration-foreground">{{ row.user.name }}</NuxtLink></template>
    <template #cell-browser="{ row }">
      <span class="flex flex-wrap items-center gap-2" :title="row.user_agent ?? undefined">{{ formatBrowser(row.user_agent) }} <Badge v-if="row.current" variant="active">this one</Badge></span>
      <span class="font-mono text-xs text-muted-foreground">{{ row.ip }}</span>
    </template>
    <template #cell-methods="{ row }">{{ formatMethods(row.methods) }}</template>
    <template #cell-seen="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.last_seen_at)">{{ formatRelative(row.last_seen_at, now) }}</span></template>
    <template #cell-expires="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.expires_at)">{{ formatRelative(row.expires_at, now) }}</span></template>
    <template #cell-actions="{ row }">
      <ConfirmButton v-if="canEnd && !row.current" size="sm" title="End this session?" :description="`${row.user.name} is signed out on ${formatBrowser(row.user_agent)} and has to sign in again.`" action="End session" :label="`End the session on ${formatBrowser(row.user_agent)}`" @confirm="$emit('end', row)">End</ConfirmButton>
    </template>
  </DataTable>
</template>
