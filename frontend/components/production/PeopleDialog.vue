<script setup lang="ts">
import type { DashboardTarget } from '~/types/api'

/** Says what one person may do about a deployment. */
const target = defineModel<DashboardTarget | null>({ required: true })
const emit = defineEmits<{ saved: [] }>()
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const form = reactive({ email: '', may_ask: true, may_approve: false })
watch(target, () => (clear(), Object.assign(form, { email: '', may_ask: true, may_approve: false })))

async function save() {
  const { id, name } = target.value!
  const gone = !form.may_ask && !form.may_approve
  const work = () => useApi().dashboards.setMember(id, { ...form, email: form.email.trim() })
  if (!(await run(work, { failed: 'Could not save it', done: gone ? `Taken off ${name}` : 'Saved', fields: ['email'] }))) return
  target.value = null
  emit('saved')
}
</script>

<template>
  <Dialog :open="target !== null" @update:open="(open) => !open && (target = null)">
    <DialogContent v-if="target">
      <DialogHeader><DialogTitle>People of {{ target.name }}</DialogTitle><DialogDescription>With both switched off the person is taken off it, and what they have open ends.</DialogDescription></DialogHeader>
      <form class="space-y-4" novalidate @submit.prevent="save">
        <FormField id="member-email" v-slot="{ field }" label="Email" help="Of an account on this server." :error="errors.email"><Input v-bind="field" v-model="form.email" type="email" autocomplete="off" /></FormField>
        <div class="flex items-center gap-3"><Switch id="member-ask" v-model="form.may_ask" /><Label for="member-ask">May ask to look at it</Label></div>
        <div class="flex items-center gap-3"><Switch id="member-approve" v-model="form.may_approve" /><Label for="member-approve">May approve what others ask</Label></div>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="target = null">Cancel</Button><Button type="submit" :disabled="busy || !form.email.trim()">Save</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
