<script setup lang="ts">
const session = useSessionStore()
const api = useApi()
const me = computed(() => session.me!)

const name = ref(me.value.user.name)
const naming = useAction({ inline: true })
async function rename() {
  if (await naming.run(() => api.me.rename(name.value), { failed: 'Could not save', done: 'Name saved', fields: ['name'] })) await session.load()
}

const email = reactive({ address: me.value.user.email, password: '' })
const mailing = useAction({ inline: true })
async function changeEmail() {
  if (!(await mailing.run(() => api.me.changeEmail(email.address, email.password), { failed: 'Could not change it', done: 'Address changed: confirm it with the link in your mail', fields: ['email'] }))) return
  email.password = ''
  await session.load()
}
</script>

<template>
  <Card>
    <CardHeader><CardTitle>Name</CardTitle><CardDescription>Applications you allow may see it.</CardDescription></CardHeader>
    <CardContent>
      <form class="flex max-w-md items-end gap-2" novalidate @submit.prevent="rename">
        <FormField id="me-name" v-slot="{ field }" class="flex-1" label="Your name" :error="naming.errors.value.name"><Input v-bind="field" v-model="name" autocomplete="name" /></FormField>
        <Button type="submit" variant="secondary" :disabled="naming.busy.value || name === me.user.name">Save</Button>
      </form>
      <p v-if="naming.failure.value" class="mt-2 text-sm text-danger" role="alert">{{ naming.failure.value }}</p>
    </CardContent>
  </Card>
  <Card>
    <CardHeader>
      <CardTitle class="flex flex-wrap items-center gap-2">Email address <Badge :variant="me.user.email_verified ? 'success' : 'warning'">{{ me.user.email_verified ? 'confirmed' : 'not confirmed' }}</Badge></CardTitle>
      <CardDescription>You sign in with it, and links to set a new password go there.</CardDescription>
    </CardHeader>
    <CardContent>
      <form class="max-w-md space-y-4" novalidate @submit.prevent="changeEmail">
        <FormField id="me-email" v-slot="{ field }" label="Address" :error="mailing.errors.value.email"><Input v-bind="field" v-model="email.address" type="email" autocomplete="email" /></FormField>
        <FormField v-if="me.password_needed && email.address !== me.user.email" id="me-email-password" v-slot="{ field }" label="Your password"><Input v-bind="field" v-model="email.password" type="password" autocomplete="current-password" /></FormField>
        <p v-if="mailing.failure.value" class="text-sm text-danger" role="alert">{{ mailing.failure.value }}</p>
        <Button type="submit" variant="secondary" :disabled="mailing.busy.value || email.address === me.user.email || (me.password_needed && !email.password)">Change address</Button>
      </form>
    </CardContent>
  </Card>
</template>
