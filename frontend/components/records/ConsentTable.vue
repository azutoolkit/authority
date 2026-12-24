<script setup lang="ts">
import { Fingerprint } from 'lucide-vue-next'
import type { Consent } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

/** What people allowed applications. `hide` leaves out the column every row would repeat. */
const props = defineProps<{ consents: Consent[]; loading?: boolean; hide?: 'user' | 'client'; canRevoke: boolean; plain?: boolean; empty?: string }>()
defineEmits<{ revoke: [consent: Consent] }>()
const now = useClock()
const columns = computed<Column[]>(() => [
  ...(props.hide === 'user' ? [] : [{ key: 'user', label: 'Who' }]),
  ...(props.hide === 'client' ? [] : [{ key: 'client', label: 'Application' }]),
  { key: 'scopes', label: 'May use' },
  { key: 'granted', label: 'Since', class: 'whitespace-nowrap' },
  { key: 'actions', label: 'Actions', hidden: true, class: 'text-right' },
])
const link = 'whitespace-nowrap underline decoration-muted-foreground/50 underline-offset-4 hover:decoration-foreground'
</script>

<template>
  <DataTable :columns="columns" :rows="consents" :loading="loading" label="Permissions" :empty="empty ?? 'Nobody has allowed an application'" :empty-icon="Fingerprint">
    <template #cell-user="{ row }"><NuxtLink :to="`/users/${row.user.id}`" :class="link">{{ row.user.name }}</NuxtLink></template>
    <template #cell-client="{ row }"><span v-if="plain" class="font-medium">{{ row.client.name }}</span><NuxtLink v-else :to="`/clients/${row.client.id}`" :class="link">{{ row.client.name }}</NuxtLink></template>
    <template #cell-scopes="{ row }"><span class="flex flex-wrap gap-1"><Badge v-for="scope in row.scopes" :key="scope" variant="muted" class="font-mono">{{ scope }}</Badge></span></template>
    <template #cell-granted="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.granted_at)">{{ formatRelative(row.granted_at, now) }}</span></template>
    <template #cell-actions="{ row }">
      <ConfirmButton v-if="canRevoke" size="sm" :title="`Take the permission of ${row.client.name} back?`" description="It loses its access and has to ask again the next time." action="Take it back" :label="`Revoke what ${row.client.name} may use`" @confirm="$emit('revoke', row)">Revoke</ConfirmButton>
    </template>
  </DataTable>
</template>
