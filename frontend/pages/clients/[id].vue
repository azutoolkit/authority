<script setup lang="ts">
import { ArrowLeft } from 'lucide-vue-next'
import type { Consent } from '~/types/api'
import { CLIENT_FIELDS, clientForm, clientInput } from '~/utils/clients'

const id = String(useRoute().params.id)
const api = useApi()
const session = useSessionStore()
const router = useRouter()
const { data: client, error, load } = useLoad(() => api.clients.show(id))
const { data: consents, loading: readingConsents, load: loadConsents } = useLoad(async () => (await api.consents.list({ client_id: id })).items)
const { data: events, loading: readingEvents, load: loadEvents } = useLoad(async () => (await api.audit.list({ target_id: id, limit: 10 })).items)
useHead({ title: () => client.value?.name ?? 'Application' })

const { busy, run } = useAction()
const editing = useAction({ inline: true })
const form = ref(clientForm())
const saved = ref('')
watch(client, (value) => {
  if (!value) return
  form.value = clientForm(value)
  saved.value = JSON.stringify(clientInput(form.value))
})
const changed = computed(() => JSON.stringify(clientInput(form.value)) !== saved.value)
const refresh = () => Promise.all([load(), loadEvents()])

async function save() {
  if (await editing.run(() => api.clients.update(id, clientInput(form.value)), { failed: 'Could not save', done: 'Saved', fields: CLIENT_FIELDS })) await refresh()
}
async function change(work: () => Promise<unknown>, done: string) {
  if (await run(work, { failed: 'That was refused', done })) await refresh()
}

const OVERLAPS = [{ value: '0', label: 'Stop at once' }, { value: '1', label: '1 hour' }, { value: '24', label: '1 day' }, { value: '168', label: '7 days' }]
const overlap = ref('24')
const secret = ref<string | null>(null)
const renew = () => change(async () => (secret.value = (await api.clients.renewSecret(id, Number(overlap.value))).secret), 'New secret made')

async function remove() {
  if (await run(() => api.clients.remove(id), { failed: 'Could not delete the application', done: 'Application deleted' })) await router.push('/clients')
}
async function revoke(consent: Consent) {
  await run(() => api.consents.revoke(consent.id), { failed: 'Could not take it back', done: 'Permission taken back' })
  await loadConsents()
}
</script>

<template>
  <Button as-child variant="ghost" size="sm" class="-ml-2 text-muted-foreground"><NuxtLink to="/clients"><ArrowLeft /> Applications</NuxtLink></Button>
  <ClosedPage v-if="!session.isViewer" />
  <FailureNote v-else-if="error" :message="error" @retry="load" />
  <Skeleton v-else-if="!client" class="h-64 w-full" />
  <template v-else>
    <PageHeader :title="client.name" :description="client.description ?? undefined"><StatusBadge :status="client.enabled ? 'enabled' : 'disabled'" /></PageHeader>

    <div class="grid items-start gap-6" :class="session.isAdmin && 'lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]'">
      <Card>
        <CardHeader><CardTitle>For its developers</CardTitle><CardDescription>What the application is configured with.</CardDescription></CardHeader>
        <CardContent>
          <FactList :facts="[{ key: 'id', label: 'Client id' }, { key: 'issuer', label: 'Issuer' }, { key: 'discovery', label: 'Discovery' }, { key: 'secret', label: 'Secret', value: client.confidential ? `changed ${formatDateTime(client.secret_changed_at)}` : 'none: it uses PKCE alone' }, ...(client.previous_secret_expires_at ? [{ key: 'old', label: 'Old secret', value: `works until ${formatDateTime(client.previous_secret_expires_at)}` }] : [])]">
            <template #id><CopyValue :value="client.id" what="Client id" /></template>
            <template #issuer><CopyValue :value="session.me!.server.issuer" what="Issuer" /></template>
            <template #discovery><CopyValue :value="`${session.me!.server.issuer}/.well-known/openid-configuration`" what="Discovery address" /></template>
          </FactList>
        </CardContent>
      </Card>

      <Card v-if="session.isAdmin">
        <CardHeader><CardTitle>Access</CardTitle></CardHeader>
        <CardContent class="space-y-5">
          <div v-if="client.confidential" class="flex flex-wrap items-end gap-2">
            <ChoiceField id="client-overlap" v-model="overlap" label="The old secret keeps working" class="w-40" :options="OVERLAPS" />
            <ConfirmButton variant="secondary" :disabled="busy" :harmless="overlap !== '0'" title="Make a new secret?" :description="overlap === '0' ? 'The secret of now stops working at once: the application cannot renew its access until it has the new one.' : 'Give the application the new one before the old one stops working.'" action="Make a new secret" @confirm="renew">New secret</ConfirmButton>
          </div>
          <div class="flex flex-wrap gap-2" :class="client.confidential ? 'border-t pt-5' : ''">
            <Button v-if="!client.enabled" variant="outline" :disabled="busy" @click="change(() => api.clients.enable(id), 'Application enabled')">Enable</Button>
            <ConfirmButton v-else :disabled="busy" :title="`Disable ${client.name}?`" description="Nobody signs in to it, and the access it has stops working, until it is enabled again." action="Disable" @confirm="change(() => api.clients.disable(id), 'Application disabled')">Disable</ConfirmButton>
            <ConfirmButton variant="destructive" :disabled="busy" :title="`Delete ${client.name}?`" description="Its client id, secret and permissions are gone for good, and people can no longer sign in to it." action="Delete" :typed="client.name" @confirm="remove">Delete</ConfirmButton>
          </div>
        </CardContent>
      </Card>
    </div>

    <Card>
      <CardHeader><CardTitle>Registration</CardTitle></CardHeader>
      <CardContent>
        <form class="space-y-6" novalidate @submit.prevent="save">
          <ClientFields v-model="form" :errors="editing.errors.value" :disabled="!session.isAdmin" />
          <p v-if="editing.failure.value" class="text-sm text-danger" role="alert">{{ editing.failure.value }}</p>
          <Button v-if="session.isAdmin" type="submit" :disabled="!changed || editing.busy.value">Save changes</Button>
        </form>
      </CardContent>
    </Card>

    <section class="space-y-3"><h2 class="text-base font-semibold">People who allowed it</h2><ConsentTable :consents="consents ?? []" :loading="readingConsents" hide="client" :can-revoke="session.isAdmin" empty="Nobody has allowed it yet" @revoke="revoke" /></section>
    <section class="space-y-3">
      <div class="flex items-center justify-between"><h2 class="text-base font-semibold">What happened to it</h2><Button as-child variant="link" size="sm"><NuxtLink :to="{ path: '/audit', query: { target_id: id } }">All of it</NuxtLink></Button></div>
      <AuditTable :events="events ?? []" :loading="readingEvents" />
    </section>
    <SecretDialog :secret="secret" title="Save the new secret" description="This is the only time it is shown." @done="secret = null" />
  </template>
</template>
