<script setup lang="ts">
import type { Role, User } from '~/types/api'

const open = defineModel<boolean>('open', { required: true })
const emit = defineEmits<{ invited: [user: User] }>()
const session = useSessionStore()
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const blank = () => ({ email: '', name: '', role: 'user' as Role })
const form = reactive(blank())
watch(open, () => (Object.assign(form, blank()), clear()))

async function send() {
  let user: User | null = null
  const sent = await run(async () => (user = await useApi().users.invite({ ...form })), { failed: 'Could not invite', done: `Invitation mailed to ${form.email}`, fields: ['email', 'name', 'role'] })
  if (!sent || !user) return
  open.value = false
  emit('invited', user)
}
</script>

<template>
  <Dialog v-model:open="open">
    <DialogContent>
      <DialogHeader><DialogTitle>Invite someone</DialogTitle><DialogDescription>They get a mail with a link to set a password.</DialogDescription></DialogHeader>
      <form class="space-y-4" novalidate @submit.prevent="send">
        <FormField id="invite-email" v-slot="{ field }" label="Email" :error="errors.email"><Input v-bind="field" v-model="form.email" type="email" autocomplete="off" required /></FormField>
        <FormField id="invite-name" v-slot="{ field }" label="Name" :error="errors.name"><Input v-bind="field" v-model="form.name" autocomplete="off" required /></FormField>
        <FormField id="invite-role" v-slot="{ field }" label="Role" help="Users sign in to applications. Viewers and above also open this console." :error="errors.role">
          <Select v-model="form.role"><SelectTrigger v-bind="field" class="w-full"><SelectValue /></SelectTrigger><SelectContent><SelectItem v-for="role in session.grantable" :key="role" :value="role">{{ roleName(role) }}</SelectItem></SelectContent></Select>
        </FormField>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="open = false">Cancel</Button><Button type="submit" :disabled="busy || !form.email || !form.name">Send invitation</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
