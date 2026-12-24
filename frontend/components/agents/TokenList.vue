<script setup lang="ts">
import { KeyRound, Plus } from 'lucide-vue-next'
import type { AgentToken } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

const session = useSessionStore()
const api = useApi()
const route = useRoute()
const router = useRouter()
const now = useClock()
const list = reactive(useList(['user_id'] as const, (filter) => api.agents.tokens(filter)))
const { run } = useAction()
const making = computed({
  get: () => route.query.new === 'yes',
  set: (open) => void router.replace({ query: { ...route.query, new: open ? 'yes' : undefined } }),
})
const secret = ref<string | null>(null)
const own = (token: AgentToken) => token.user.id === session.me?.user.id
const COLUMNS: Column[] = [
  { key: 'name', label: 'Agent' },
  { key: 'user', label: 'Acts for' },
  { key: 'access', label: 'Access', class: 'whitespace-nowrap' },
  { key: 'used', label: 'Last used', class: 'whitespace-nowrap' },
  { key: 'expires', label: 'Ends', class: 'whitespace-nowrap' },
  { key: 'actions', label: 'Actions', hidden: true, class: 'text-right' },
]

async function revoke(token: AgentToken) {
  if (await run(() => api.agents.revokeToken(token.id, own(token)), { failed: 'Could not revoke it', done: `${token.name} is locked out` })) list.replace(token.id, null)
}
function made(text: string) {
  secret.value = text
  void list.load()
}
</script>

<template>
  <div class="flex flex-wrap items-center justify-between gap-3">
    <p class="max-w-prose text-sm text-muted-foreground">Tokens for agents that cannot sign in with OAuth. Applications that can are listed under <NuxtLink to="/consents" class="underline underline-offset-4">Permissions</NuxtLink>.</p>
    <Button @click="making = true"><Plus /> Make a token</Button>
  </div>
  <FailureNote :message="list.error" @retry="list.load()" />
  <DataTable v-if="!list.error || list.items.length" :columns="COLUMNS" :rows="list.items" :loading="list.loading" label="Tokens of agents" empty="No tokens" empty-help="Make one for an assistant that speaks MCP." :empty-icon="KeyRound">
    <template #cell-name="{ row }">{{ row.name }}<span class="block font-mono text-xs text-muted-foreground">…{{ row.hint }}</span></template>
    <template #cell-user="{ row }"><NuxtLink :to="`/users/${row.user.id}`" class="whitespace-nowrap underline decoration-muted-foreground/50 underline-offset-4 hover:decoration-foreground">{{ row.user.name }}</NuxtLink></template>
    <template #cell-access="{ row }">{{ row.access === 'write' ? 'Read, ask for changes' : 'Read' }}</template>
    <template #cell-used="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.last_used_at)">{{ formatRelative(row.last_used_at, now) }}</span></template>
    <template #cell-expires="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.expires_at)">{{ row.expired ? 'ended' : formatRelative(row.expires_at, now) }}</span></template>
    <template #cell-actions="{ row }">
      <ConfirmButton v-if="own(row) || session.isAdmin" size="sm" :title="`Revoke ${row.name}?`" description="The agent is locked out at once. Changes it asked for that still wait will not happen." action="Revoke" :label="`Revoke ${row.name}`" @confirm="revoke(row)">Revoke</ConfirmButton>
    </template>
  </DataTable>
  <Pagination :shown="list.items.length" :more="!!list.cursor" :loading="list.loading" noun="token" @more="list.load(true)" />

  <TokenDialog v-model:open="making" @made="made" />
  <SecretDialog :secret="secret" title="Save the token" description="It is not shown again. Give it to the agent and to nobody else." @done="secret = null">
    <div v-if="secret && session.me" class="min-w-0 space-y-1.5">
      <p class="text-sm font-medium">For an MCP client</p>
      <pre class="overflow-x-auto rounded-lg border bg-muted p-3 font-mono text-xs" tabindex="0">{{ clientConfig(session.me.server.issuer, secret) }}</pre>
    </div>
  </SecretDialog>
</template>
