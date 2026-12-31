<script setup lang="ts">
import type { DashboardTarget } from '~/types/api'

/** Adds a deployment (`new`), or changes one. */
const target = defineModel<DashboardTarget | 'new' | null>({ required: true })
const emit = defineEmits<{ saved: [] }>()
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const form = reactive({ name: '', resource: '', max_minutes: '240', enabled: true })
const known = computed(() => (target.value === 'new' ? null : target.value))
watch(target, (value) => {
  clear()
  if (value) Object.assign(form, value === 'new' ? { name: '', resource: '', max_minutes: '240', enabled: true } : { ...value, max_minutes: String(value.max_minutes) })
})

async function save() {
  const input = { name: form.name.trim(), resource: form.resource.trim(), max_minutes: Number(form.max_minutes), enabled: form.enabled }
  const work = () => (known.value ? useApi().dashboards.updateTarget(known.value.id, input) : useApi().dashboards.createTarget(input))
  if (!(await run(work, { failed: 'Could not save it', done: `${input.name} saved`, fields: ['name', 'resource', 'max_minutes'] }))) return
  target.value = null
  emit('saved')
}
</script>

<template>
  <Dialog :open="target !== null" @update:open="(open) => !open && (target = null)">
    <DialogContent v-if="target">
      <DialogHeader><DialogTitle>{{ known ? `Edit ${known.name}` : 'Add a deployment' }}</DialogTitle><DialogDescription>{{ known ? 'Another address, or switching it off, ends what was approved.' : 'Say who may ask and who approves next.' }}</DialogDescription></DialogHeader>
      <form class="space-y-4" novalidate @submit.prevent="save">
        <FormField id="target-name" v-slot="{ field }" label="Name" help="Small letters, digits and -" :error="errors.name"><Input v-bind="field" v-model="form.name" autocomplete="off" spellcheck="false" maxlength="63" placeholder="ledger-production" /></FormField>
        <FormField id="target-resource" v-slot="{ field }" label="Address" help="What the application has in REMOTE_DASHBOARD_URL. Https, no path; each deployment has its own." :error="errors.resource"><Input v-bind="field" v-model="form.resource" autocomplete="off" spellcheck="false" /></FormField>
        <FormField id="target-minutes" v-slot="{ field }" label="Longest approval, in minutes" :error="errors.max_minutes"><Input v-bind="field" v-model="form.max_minutes" type="number" min="15" max="240" /></FormField>
        <div class="flex items-center gap-3"><Switch id="target-enabled" v-model="form.enabled" /><Label for="target-enabled">People may ask to look at it</Label></div>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="target = null">Cancel</Button><Button type="submit" :disabled="busy || !form.name.trim() || !form.resource.trim()">Save</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
