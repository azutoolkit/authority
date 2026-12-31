<script setup lang="ts">
import { Plus, Server } from 'lucide-vue-next'
import type { DashboardMember, DashboardTarget } from '~/types/api'

const session = useSessionStore()
const api = useApi()
const targets = ref<DashboardTarget[]>([])
const loading = ref(true)
const error = ref<string | null>(null)
const { busy, run } = useAction()
const editing = ref<DashboardTarget | 'new' | null>(null)
const joining = ref<DashboardTarget | null>(null)

async function load() {
  try {
    targets.value = await api.dashboards.targets()
    error.value = null
  } catch (e) {
    error.value = messageOf(e)
  } finally {
    loading.value = false
  }
}
onMounted(load)

const approvers = (target: DashboardTarget) => target.members.filter((member) => member.may_approve).length
const does = ({ may_ask, may_approve }: DashboardMember) => (may_ask && may_approve ? 'asks and approves' : may_ask ? 'asks' : 'approves')
async function remove(target: DashboardTarget) {
  await run(() => api.dashboards.removeTarget(target.id), { failed: 'Could not delete it', done: `${target.name} deleted` })
  void load()
}
</script>

<template>
  <div class="flex flex-wrap items-center justify-between gap-3">
    <p class="max-w-prose text-sm text-muted-foreground">The deployments whose dashboard may be looked at, and who may ask and approve. Nobody approves their own request, so name two who approve.</p>
    <Button v-if="session.isSuperAdmin" @click="editing = 'new'"><Plus /> Add a deployment</Button>
  </div>
  <FailureNote :message="error" @retry="load" />
  <div v-if="targets.length" class="grid gap-4 lg:grid-cols-2">
    <Card v-for="target in targets" :key="target.id" class="gap-4" role="group" :aria-label="target.name">
      <CardHeader>
        <CardTitle class="flex flex-wrap items-center gap-2">{{ target.name }} <StatusBadge :status="target.enabled ? 'enabled' : 'disabled'" /></CardTitle>
        <CardDescription class="break-all font-mono text-xs">{{ target.resource }}</CardDescription>
      </CardHeader>
      <CardContent class="space-y-3">
        <FactList :facts="[{ key: 'minutes', label: 'At most', value: `${target.max_minutes} minutes` }, { key: 'members', label: 'People' }]">
          <template #members>
            <ul v-if="target.members.length" class="space-y-1"><li v-for="member in target.members" :key="member.user.id">{{ member.user.name }} <span class="text-muted-foreground">{{ does(member) }}</span></li></ul>
            <span v-else>Nobody yet</span>
          </template>
        </FactList>
        <p v-if="approvers(target) < 2" class="text-xs text-muted-foreground">{{ approvers(target) ? 'One person approves: their own requests wait for nobody.' : 'Nobody approves, so nobody can ask.' }}</p>
      </CardContent>
      <CardFooter v-if="session.isSuperAdmin" class="flex-wrap gap-2">
        <Button variant="outline" :aria-label="`People of ${target.name}`" @click="joining = target">People</Button>
        <Button variant="outline" :aria-label="`Edit ${target.name}`" @click="editing = target">Edit</Button>
        <ConfirmButton :title="`Delete ${target.name}?`" description="Whoever looks at it is locked out at once, and its requests are deleted. The audit log keeps them." action="Delete" :typed="target.name" :disabled="busy" :label="`Delete ${target.name}`" @confirm="remove(target)">Delete</ConfirmButton>
      </CardFooter>
    </Card>
  </div>
  <EmptyState v-else-if="!loading && !error" :icon="Server" title="No deployments" description="A super admin adds one with the address the application has in REMOTE_DASHBOARD_URL." />

  <DeploymentDialog v-model="editing" @saved="load" />
  <PeopleDialog v-model="joining" @saved="load" />
</template>
