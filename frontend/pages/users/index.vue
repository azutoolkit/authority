<script setup lang="ts">
import { Plus, ShieldCheck, Users } from 'lucide-vue-next'
import { ROLES } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

useHead({ title: 'Users' })
const session = useSessionStore()
const route = useRoute()
const router = useRouter()
const now = useClock()
const api = useApi()
const list = reactive(useList(['q', 'role', 'status'] as const, (filter) => api.users.list(filter)))

// The command palette opens the dialog through the address
const inviting = computed({
  get: () => session.isAdmin && route.query.invite === 'yes',
  set: (open) => void router.replace({ query: { ...route.query, invite: open ? 'yes' : undefined } }),
})
const COLUMNS: Column[] = [
  { key: 'user', label: 'Account' },
  { key: 'role', label: 'Role', class: 'whitespace-nowrap' },
  { key: 'status', label: 'Status' },
  { key: 'factor', label: 'Second factor' },
  { key: 'seen', label: 'Last sign-in', class: 'whitespace-nowrap' },
]
const STATUSES = ['active', 'locked', 'disabled', 'unverified'].map((value) => ({ value, label: value }))
</script>

<template>
  <PageHeader title="Users" description="Everyone with an account on this server.">
    <Button v-if="session.isAdmin" @click="inviting = true"><Plus /> Invite</Button>
  </PageHeader>
  <ClosedPage v-if="!session.isViewer" />
  <template v-else>
    <FilterBar label="Filter users" :filtered="list.filtered" @apply="list.apply" @reset="list.reset">
      <div class="min-w-48 flex-1 space-y-1.5 sm:max-w-xs"><Label for="users-q">Name or email</Label><Input id="users-q" v-model="list.form.q" type="search" /></div>
      <ChoiceField id="users-role" v-model="list.form.role" label="Role" any="Any" :options="ROLES.map((role) => ({ value: role, label: roleName(role) }))" />
      <ChoiceField id="users-status" v-model="list.form.status" label="Status" any="Any" :options="STATUSES" />
    </FilterBar>
    <FailureNote :message="list.error" @retry="list.load()" />
    <DataTable v-if="!list.error || list.items.length" :columns="COLUMNS" :rows="list.items" :loading="list.loading" label="Users" :empty="list.filtered ? 'No account matches' : 'No accounts yet'" :empty-icon="Users">
      <template #cell-user="{ row }">
        <NuxtLink :to="`/users/${row.id}`" class="font-medium underline decoration-transparent underline-offset-4 hover:decoration-foreground">{{ row.name }}</NuxtLink>
        <span class="block whitespace-nowrap text-xs text-muted-foreground">{{ row.email }}</span>
      </template>
      <template #cell-role="{ row }">{{ roleName(row.role) }}</template>
      <template #cell-status="{ row }"><span class="flex flex-wrap gap-1"><StatusBadge :status="row.status" /><Badge v-if="!row.email_verified" variant="warning">unverified</Badge></span></template>
      <template #cell-factor="{ row }"><span v-if="row.two_factor" class="flex items-center gap-1.5"><ShieldCheck class="size-4 text-success" aria-hidden="true" /> on</span><span v-else class="text-muted-foreground">off</span></template>
      <template #cell-seen="{ row }"><span class="text-muted-foreground" :title="formatDateTime(row.last_signed_in_at)">{{ formatRelative(row.last_signed_in_at, now) }}</span></template>
    </DataTable>
    <Pagination :shown="list.items.length" :more="!!list.cursor" :loading="list.loading" noun="account" @more="list.load(true)" />
    <InviteDialog v-model:open="inviting" @invited="(user) => router.push(`/users/${user.id}`)" />
  </template>
</template>
