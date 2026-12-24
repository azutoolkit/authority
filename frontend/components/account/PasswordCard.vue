<script setup lang="ts">
const session = useSessionStore()
const { busy, errors, failure, run } = useAction({ inline: true })
const form = reactive({ current: '', password: '', again: '' })
const differs = computed(() => form.again !== '' && form.again !== form.password)
const has = computed(() => session.me!.password_needed)

async function save() {
  if (!(await run(() => useApi().me.changePassword(form.password, form.current), { failed: 'Could not change it', done: 'Password saved. You are signed out everywhere else.', fields: ['password'] }))) return
  Object.assign(form, { current: '', password: '', again: '' })
  await session.load()
}
</script>

<template>
  <Card>
    <CardHeader><CardTitle>Password</CardTitle><CardDescription>{{ has ? 'A new one signs you out everywhere else.' : 'You have none yet: you sign in with another provider.' }}</CardDescription></CardHeader>
    <CardContent>
      <form class="max-w-md space-y-4" novalidate @submit.prevent="save">
        <input type="text" name="username" autocomplete="username" class="hidden" :value="session.me!.user.email" readonly aria-hidden="true" tabindex="-1">
        <FormField v-if="has" id="me-current" v-slot="{ field }" label="Password now"><Input v-bind="field" v-model="form.current" type="password" autocomplete="current-password" /></FormField>
        <FormField id="me-password" v-slot="{ field }" label="New password" :error="errors.password"><Input v-bind="field" v-model="form.password" type="password" autocomplete="new-password" /></FormField>
        <FormField id="me-again" v-slot="{ field }" label="New password again" :error="differs ? 'is not the same' : undefined"><Input v-bind="field" v-model="form.again" type="password" autocomplete="new-password" /></FormField>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <Button type="submit" variant="secondary" :disabled="busy || !form.password || form.again !== form.password || (has && !form.current)">{{ has ? 'Change password' : 'Set password' }}</Button>
      </form>
    </CardContent>
  </Card>
</template>
