<script setup lang="ts">
/** Makes a token for an agent of the caller and hands its text on, which the server gives this once. */
const open = defineModel<boolean>('open', { required: true })
const emit = defineEmits<{ made: [secret: string] }>()
const session = useSessionStore()
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const blank = () => ({ name: '', access: 'read' as 'read' | 'write', days: '30', password: '' })
const form = reactive(blank())
watch(open, () => (Object.assign(form, blank()), clear()))
const needed = computed(() => session.me?.password_needed ?? true)
const DAYS = [['7', 'A week'], ['30', '30 days'], ['90', '90 days'], ['365', 'A year']] as const

async function make() {
  let secret = ''
  const work = async () => (secret = (await useApi().agents.createToken({ ...form, days: Number(form.days) })).secret)
  if (!(await run(work, { failed: 'Could not make the token', fields: ['name', 'access', 'days'] }))) return
  open.value = false
  emit('made', secret)
}
</script>

<template>
  <Dialog v-model:open="open">
    <DialogContent>
      <DialogHeader><DialogTitle>Make a token for an agent</DialogTitle><DialogDescription>The agent acts for you and sees what you see. It stops when you lose your role, change your password or revoke the token.</DialogDescription></DialogHeader>
      <form class="space-y-4" novalidate @submit.prevent="make">
        <FormField id="token-name" v-slot="{ field }" label="Name" help="What the audit log calls the agent." :error="errors.name"><Input v-bind="field" v-model="form.name" autocomplete="off" maxlength="60" placeholder="Laptop assistant" /></FormField>
        <FormField id="token-access" v-slot="{ field }" label="Access" :help="form.access === 'write' ? 'A person allows each change on this page before it happens.' : 'It changes nothing.'" :error="errors.access">
          <Select v-model="form.access"><SelectTrigger v-bind="field" class="w-full"><SelectValue /></SelectTrigger><SelectContent><SelectItem value="read">Read</SelectItem><SelectItem v-if="session.isAdmin" value="write">Read, and ask for changes</SelectItem></SelectContent></Select>
        </FormField>
        <FormField id="token-days" v-slot="{ field }" label="Works for" :error="errors.days">
          <Select v-model="form.days"><SelectTrigger v-bind="field" class="w-full"><SelectValue /></SelectTrigger><SelectContent><SelectItem v-for="[value, label] in DAYS" :key="value" :value="value">{{ label }}</SelectItem></SelectContent></Select>
        </FormField>
        <FormField v-if="needed" id="token-password" v-slot="{ field }" label="Your password"><Input v-bind="field" v-model="form.password" type="password" autocomplete="current-password" /></FormField>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="open = false">Cancel</Button><Button type="submit" :disabled="busy || !form.name.trim() || (needed && !form.password)">Make the token</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
