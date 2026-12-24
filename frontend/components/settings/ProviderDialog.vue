<script setup lang="ts">
import type { Provider } from '~/types/api'

const provider = defineModel<Provider | null>({ required: true })
const emit = defineEmits<{ saved: [] }>()
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const form = reactive({ client_id: '', secret: '', tenant: '', enabled: true })
watch(provider, (value) => {
  clear()
  if (value) Object.assign(form, { client_id: value.client_id ?? '', secret: '', tenant: value.tenant ?? '', enabled: value.configured ? value.enabled : true })
})

async function save() {
  const { name, label } = provider.value!
  const input = { client_id: form.client_id.trim(), enabled: form.enabled, ...(form.secret ? { secret: form.secret } : {}), ...(form.tenant.trim() ? { tenant: form.tenant.trim() } : {}) }
  if (await run(() => useApi().providers.save(name, input), { failed: 'Could not save', done: `${label} saved`, fields: ['client_id', 'secret', 'tenant'] })) {
    provider.value = null
    emit('saved')
  }
}
</script>

<template>
  <Dialog :open="provider !== null" @update:open="(open) => !open && (provider = null)">
    <DialogContent v-if="provider">
      <DialogHeader><DialogTitle>Sign in with {{ provider.label }}</DialogTitle><DialogDescription>Register this server at {{ provider.label }} first, with the redirect address below.</DialogDescription></DialogHeader>
      <form class="space-y-4" novalidate @submit.prevent="save">
        <div class="space-y-1.5"><p class="text-sm font-medium">Redirect address</p><div class="rounded-md border bg-muted px-3 py-1"><CopyValue :value="provider.callback" what="Redirect address" /></div></div>
        <FormField id="provider-client" v-slot="{ field }" label="Client id" :error="errors.client_id"><Input v-bind="field" v-model="form.client_id" autocomplete="off" spellcheck="false" /></FormField>
        <FormField id="provider-secret" v-slot="{ field }" label="Secret" :help="provider.configured ? 'Leave it empty to keep the one that is set.' : undefined" :error="errors.secret"><Input v-bind="field" v-model="form.secret" type="password" autocomplete="new-password" /></FormField>
        <FormField v-if="provider.name === 'microsoft'" id="provider-tenant" v-slot="{ field }" label="Tenant" help="Empty for accounts of any organization." :error="errors.tenant"><Input v-bind="field" v-model="form.tenant" autocomplete="off" spellcheck="false" /></FormField>
        <div class="flex items-center gap-3"><Switch id="provider-enabled" v-model="form.enabled" /><Label for="provider-enabled">Offer it on the sign-in page</Label></div>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="provider = null">Cancel</Button><Button type="submit" :disabled="busy || !form.client_id.trim()">Save</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
