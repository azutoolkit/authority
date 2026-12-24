<script setup lang="ts">
import { ArrowLeft } from 'lucide-vue-next'
import type { ClientSecret } from '~/types/api'
import { CLIENT_FIELDS, CLIENT_KINDS, clientForm, clientInput } from '~/utils/clients'

useHead({ title: 'Register an application' })
const session = useSessionStore()
const router = useRouter()
const { busy, errors, failure, run } = useAction({ inline: true })
const form = ref(clientForm())
const kind = ref<string>('web')
const made = ref<ClientSecret | null>(null)

function choose(id: string) {
  const chosen = CLIENT_KINDS.find((entry) => entry.id === id)
  if (!chosen) return
  kind.value = id
  form.value = { ...form.value, confidential: chosen.confidential, grant_types: [...chosen.grant_types], scopes: [...chosen.scopes] }
}

async function register() {
  const saved = await run(async () => (made.value = await useApi().clients.create(clientInput(form.value))), { failed: 'Could not register it', done: 'Application registered', fields: CLIENT_FIELDS })
  if (saved && !made.value?.secret) await show()
}
const show = () => router.push(`/clients/${made.value?.client.id}`)
</script>

<template>
  <Button as-child variant="ghost" size="sm" class="-ml-2 text-muted-foreground"><NuxtLink to="/clients"><ArrowLeft /> Applications</NuxtLink></Button>
  <PageHeader title="Register an application" description="It gets a client id, and a secret when it can keep one." />
  <ClosedPage v-if="!session.isAdmin" needs="admin" />
  <form v-else class="space-y-6" novalidate @submit.prevent="register">
    <fieldset class="space-y-2">
      <legend class="text-sm font-medium">What kind of application is it?</legend>
      <div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <label v-for="entry in CLIENT_KINDS" :key="entry.id" class="flex cursor-pointer items-start gap-3 rounded-lg border bg-card p-4 has-[:checked]:border-primary has-[:focus-visible]:ring-2 has-[:focus-visible]:ring-ring">
          <input type="radio" name="kind" class="mt-1 outline-none" :value="entry.id" :checked="kind === entry.id" @change="choose(entry.id)">
          <span><span class="block text-sm font-medium">{{ entry.label }}</span><span class="block text-xs text-muted-foreground">{{ entry.help }}</span></span>
        </label>
      </div>
    </fieldset>
    <Card><CardContent><ClientFields v-model="form" :errors="errors" /></CardContent></Card>
    <p v-if="failure || Object.keys(errors).length" class="text-sm text-danger" role="alert">{{ failure ?? 'Correct the fields marked above.' }}</p>
    <Button type="submit" :disabled="busy || !form.name.trim()">Register</Button>
  </form>
  <SecretDialog :secret="made?.secret ?? null" title="Save the secret" description="The application proves with it who it is. This is the only time it is shown; if it is lost, make a new one." @done="show" />
</template>
