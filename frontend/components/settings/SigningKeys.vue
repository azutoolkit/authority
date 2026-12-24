<script setup lang="ts">
import type { SigningKey } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

const session = useSessionStore()
const api = useApi()
const { data: keys, loading, error, load } = useLoad(() => api.signingKeys.list())
const { busy, run } = useAction()
const COLUMNS: Column[] = [{ key: 'id', label: 'Key' }, { key: 'state', label: 'State' }, { key: 'from', label: 'Signs from', class: 'whitespace-nowrap' }]
const state = (key: SigningKey) => (key.signing ? 'signs' : Date.parse(key.signs_from) > Date.now() ? 'next' : 'old')

async function rotate(immediately: boolean) {
  await run(() => api.signingKeys.rotate(immediately), { failed: 'Could not make a new key', done: 'New key made' })
  await load()
}
</script>

<template>
  <FailureNote :message="error" @retry="load" />
  <div class="flex flex-wrap items-center justify-between gap-3">
    <p class="max-w-prose text-sm text-muted-foreground">Tokens are signed with these keys, and applications check them with the published half. A new key is published for a while before it signs.</p>
    <div v-if="session.isSuperAdmin" class="flex flex-wrap gap-2">
      <ConfirmButton :harmless="true" :disabled="busy" title="Make a new signing key?" description="It starts to sign in 15 minutes, so that applications know it by then. Tokens signed before keep working." action="Make a key" @confirm="rotate(false)">New key</ConfirmButton>
      <ConfirmButton variant="destructive" :disabled="busy" title="Replace every key at once?" description="Only when a key leaked. Every token signed before stops working at once: people have to sign in to their applications again." action="Replace them" typed="replace" @confirm="rotate(true)">A key leaked</ConfirmButton>
    </div>
  </div>
  <DataTable v-if="!error" :columns="COLUMNS" :rows="keys ?? []" :loading="loading" label="Signing keys" empty="No keys">
    <template #cell-id="{ row }"><span class="break-all font-mono text-xs">{{ row.id }}</span></template>
    <template #cell-state="{ row }"><Badge :variant="{ signs: 'success', next: 'active', old: 'muted' }[state(row)] as 'success' | 'active' | 'muted'">{{ { signs: 'signs now', next: 'published, signs next', old: 'still accepted' }[state(row)] }}</Badge></template>
    <template #cell-from="{ row }"><span class="text-muted-foreground">{{ formatDateTime(row.signs_from) }}</span></template>
  </DataTable>
</template>
