<script setup lang="ts">
import { ArrowLeft, KeyRound } from 'lucide-vue-next'
import type { Consent, Role, Session } from '~/types/api'

const id = String(useRoute().params.id)
const api = useApi()
const session = useSessionStore()
const router = useRouter()
const now = useClock()

const { data: user, error, load } = useLoad(() => api.users.show(id))
const { data: sessions, loading: readingSessions, load: loadSessions } = useLoad(async () => (await api.sessions.list({ user_id: id })).items)
const { data: consents, loading: readingConsents, load: loadConsents } = useLoad(async () => (await api.consents.list({ user_id: id })).items)
const { data: identities } = useLoad(() => api.users.identities(id))
const { data: events, loading: readingEvents, load: loadEvents } = useLoad(async () => (await api.audit.list({ target_id: id, limit: 10 })).items)
useHead({ title: () => user.value?.name ?? 'User' })

const self = computed(() => session.me?.user.id === id)
const manages = computed(() => !!user.value && session.manages(user.value))
const { busy, run } = useAction()

/** A change that answers the account as it is now. */
async function change(work: () => Promise<unknown>, done: string) {
  await run(work, { failed: 'That was refused', done })
  await Promise.all([load(), loadSessions(), loadEvents()])
}

const form = reactive({ name: '', email: '' })
watch(user, (value) => value && Object.assign(form, { name: value.name, email: value.email }))
const editing = useAction({ inline: true })
const changed = computed(() => !!user.value && (form.name !== user.value.name || form.email !== user.value.email))
async function save() {
  const saved = await editing.run(() => api.users.update(id, { ...form }), { failed: 'Could not save', done: 'Saved', fields: ['name', 'email'] })
  if (saved) await Promise.all([load(), loadEvents()])
}

const role = ref<Role>('user')
watch(user, (value) => value && (role.value = value.role))

async function remove() {
  if (await run(() => api.users.remove(id), { failed: 'Could not delete the account', done: 'Account deleted' })) await router.push('/users')
}
async function endSession(ended: Session) {
  await run(() => api.sessions.end(ended.id), { failed: 'Could not end the session', done: 'Session ended' })
  await loadSessions()
}
async function revoke(consent: Consent) {
  await run(() => api.consents.revoke(consent.id), { failed: 'Could not take it back', done: 'Permission taken back' })
  await loadConsents()
}
</script>

<template>
  <Button as-child variant="ghost" size="sm" class="-ml-2 text-muted-foreground"><NuxtLink to="/users"><ArrowLeft /> Users</NuxtLink></Button>
  <ClosedPage v-if="!session.isViewer" />
  <FailureNote v-else-if="error" :message="error" @retry="load" />
  <Skeleton v-else-if="!user" class="h-64 w-full" />
  <template v-else>
    <PageHeader :title="user.name" :description="user.email">
      <StatusBadge :status="user.status" />
      <Badge v-if="!user.email_verified" variant="warning">unverified</Badge>
    </PageHeader>
    <p v-if="self" class="rounded-lg border bg-card p-3 text-sm">This is you. <NuxtLink to="/account" class="underline underline-offset-4">Change your own account</NuxtLink> on its own page.</p>

    <div class="grid items-start gap-6" :class="manages && 'lg:grid-cols-[minmax(0,3fr)_minmax(0,2fr)]'">
      <Card>
        <CardHeader><CardTitle>Account</CardTitle></CardHeader>
        <CardContent class="space-y-6">
          <FactList
            :facts="[
              { key: 'id', label: 'Id' },
              { key: 'signed', label: 'Last sign-in', value: `${formatDateTime(user.last_signed_in_at)}` },
              { key: 'factor', label: 'Second factor', value: user.two_factor ? 'on' : 'off' },
              { key: 'password', label: 'Password', value: user.has_password ? 'set' : 'none' },
              { key: 'identities', label: 'Also signs in with' },
              ...(user.locked_until ? [{ key: 'locked', label: 'Locked', value: `for another ${formatRelative(user.locked_until, now).replace('in ', '')}` }] : []),
              { key: 'created', label: 'Created', value: formatDateTime(user.created_at) },
            ]"
          >
            <template #id><CopyValue :value="user.id" what="Id" /></template>
            <template #identities>{{ identities?.length ? identities.map((identity) => `${identity.label}${identity.email ? ` (${identity.email})` : ''}`).join(', ') : 'nothing else' }}</template>
          </FactList>
          <form v-if="manages" class="grid gap-4 border-t pt-5 sm:grid-cols-2" novalidate @submit.prevent="save">
            <FormField id="user-name" v-slot="{ field }" label="Name" :error="editing.errors.value.name"><Input v-bind="field" v-model="form.name" autocomplete="off" /></FormField>
            <FormField id="user-email" v-slot="{ field }" label="Email" :error="editing.errors.value.email"><Input v-bind="field" v-model="form.email" type="email" autocomplete="off" /></FormField>
            <p v-if="editing.failure.value" class="text-sm text-danger sm:col-span-2" role="alert">{{ editing.failure.value }}</p>
            <div class="sm:col-span-2"><Button type="submit" variant="secondary" :disabled="!changed || editing.busy.value">Save</Button></div>
          </form>
        </CardContent>
      </Card>

      <Card v-if="manages">
        <CardHeader><CardTitle>Access</CardTitle></CardHeader>
        <CardContent class="space-y-5">
          <div class="flex flex-wrap items-end gap-2">
            <ChoiceField id="user-role" v-model="role" label="Role" class="w-40" :options="session.grantable.map((name) => ({ value: name, label: roleName(name) }))" />
            <ConfirmButton
              variant="secondary" :harmless="true" :disabled="busy || role === user.role" :title="`Make ${user.name} ${roleName(role).toLowerCase()}?`"
              description="It takes effect at once." action="Change role" @confirm="change(() => api.users.setRole(id, role), 'Role changed')"
            >Change role</ConfirmButton>
          </div>
          <div class="flex flex-wrap gap-2 border-t pt-5">
            <Button v-if="user.status === 'locked'" variant="outline" :disabled="busy" @click="change(() => api.users.unlock(id), 'Unlocked')">Unlock</Button>
            <Button variant="outline" :disabled="busy" @click="change(() => api.users.sendPasswordLink(id), 'Link mailed')"><KeyRound /> Mail a password link</Button>
            <ConfirmButton v-if="user.two_factor" :disabled="busy" title="Turn off their second factor?" description="For someone who lost their app and their recovery codes. Make sure that it is really them who asks: until they set it up again, the password alone signs them in." action="Turn it off" @confirm="change(() => api.users.removeTwoFactor(id), 'Second factor turned off')">Turn off second factor</ConfirmButton>
            <ConfirmButton v-if="sessions?.length" :disabled="busy" title="End all their sessions?" description="They are signed out everywhere and have to sign in again." action="End sessions" @confirm="change(() => api.users.endSessions(id), 'Sessions ended')">End all sessions</ConfirmButton>
          </div>
          <div class="flex flex-wrap gap-2 border-t pt-5">
            <Button v-if="user.status === 'disabled'" variant="outline" :disabled="busy" @click="change(() => api.users.enable(id), 'Account enabled')">Enable</Button>
            <ConfirmButton v-else :disabled="busy" :title="`Disable ${user.name}?`" description="Their sessions end, applications lose their access, and nobody signs in to the account until it is enabled again." action="Disable" @confirm="change(() => api.users.disable(id), 'Account disabled')">Disable</ConfirmButton>
            <ConfirmButton variant="destructive" :disabled="busy" :title="`Delete ${user.name}?`" description="The account, its sessions and its permissions are gone for good. The audit log keeps what happened." action="Delete" :typed="user.email" @confirm="remove">Delete</ConfirmButton>
          </div>
        </CardContent>
      </Card>
    </div>

    <section class="space-y-3"><h2 class="text-base font-semibold">Sessions</h2><SessionTable :sessions="sessions ?? []" :loading="readingSessions" :can-end="session.isAdmin" empty="Not signed in anywhere" @end="endSession" /></section>
    <section class="space-y-3"><h2 class="text-base font-semibold">Applications they allowed</h2><ConsentTable :consents="consents ?? []" :loading="readingConsents" hide="user" :can-revoke="session.isAdmin" empty="They have not allowed any application" @revoke="revoke" /></section>
    <section class="space-y-3">
      <div class="flex items-center justify-between"><h2 class="text-base font-semibold">What happened to this account</h2><Button as-child variant="link" size="sm"><NuxtLink :to="{ path: '/audit', query: { target_id: id } }">All of it</NuxtLink></Button></div>
      <AuditTable :events="events ?? []" :loading="readingEvents" />
    </section>
  </template>
</template>
