<script setup lang="ts">
import { KeyRound, Plus } from 'lucide-vue-next'
import type { Scope } from '~/types/api'
import type { Column } from '~/components/common/DataTable.vue'

useHead({ title: 'Scopes' })
const session = useSessionStore()
const api = useApi()
const { data: scopes, loading, error, load } = useLoad(() => api.scopes.list())
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const COLUMNS: Column[] = [
  { key: 'name', label: 'Scope', class: 'whitespace-nowrap' },
  { key: 'description', label: 'What people read' },
  { key: 'actions', label: 'Actions', hidden: true, class: 'text-right whitespace-nowrap' },
]

/** The scope in the dialog: a new one has no id. */
const editing = ref<{ id: string | null; name: string; description: string } | null>(null)
const edit = (scope?: Scope) => (clear(), (editing.value = { id: scope?.id ?? null, name: scope?.name ?? '', description: scope?.description ?? '' }))

async function save() {
  const scope = editing.value
  if (!scope) return
  const work = () => (scope.id ? api.scopes.describe(scope.id, scope.description) : api.scopes.create({ name: scope.name.trim(), description: scope.description }))
  if (await run(work, { failed: 'Could not save the scope', done: 'Saved', fields: ['name', 'description'] })) {
    editing.value = null
    await load()
  }
}
const removing = useAction()
async function remove(scope: Scope) {
  await removing.run(() => api.scopes.remove(scope.id!), { failed: 'Could not delete the scope', done: `${scope.name} deleted` })
  await load()
}
</script>

<template>
  <PageHeader title="Scopes" description="What an application may ask a person for."><Button v-if="session.isAdmin" @click="edit()"><Plus /> Add a scope</Button></PageHeader>
  <ClosedPage v-if="!session.isViewer" />
  <template v-else>
    <FailureNote :message="error" @retry="load" />
    <DataTable v-if="!error" :columns="COLUMNS" :rows="scopes ?? []" :loading="loading" label="Scopes" empty="No scopes" :empty-icon="KeyRound">
      <template #cell-name="{ row }"><span class="flex items-center gap-2"><span class="font-mono text-xs">{{ row.name }}</span><Badge v-if="row.standard" variant="muted">standard</Badge></span></template>
      <template #cell-description="{ row }">{{ row.description }}</template>
      <template #cell-actions="{ row }">
        <span v-if="session.isAdmin && !row.standard" class="inline-flex gap-2">
          <Button size="sm" variant="outline" :aria-label="`Change ${row.name}`" @click="edit(row)">Change</Button>
          <ConfirmButton size="sm" :title="`Delete ${row.name}?`" description="It is refused while an application may still ask for it." action="Delete" :label="`Delete ${row.name}`" @confirm="remove(row)">Delete</ConfirmButton>
        </span>
      </template>
    </DataTable>
  </template>

  <Dialog :open="editing !== null" @update:open="(open) => !open && (editing = null)">
    <DialogContent v-if="editing">
      <DialogHeader><DialogTitle>{{ editing.id ? `Change ${editing.name}` : 'Add a scope' }}</DialogTitle><DialogDescription>People read the description when an application asks for the scope.</DialogDescription></DialogHeader>
      <form class="space-y-4" novalidate @submit.prevent="save">
        <FormField v-if="!editing.id" id="scope-name" v-slot="{ field }" label="Name" help="What applications send, such as reports:read." :error="errors.name"><Input v-bind="field" v-model="editing.name" class="font-mono" autocomplete="off" spellcheck="false" /></FormField>
        <FormField id="scope-description" v-slot="{ field }" label="Description" :error="errors.description"><Input v-bind="field" v-model="editing.description" autocomplete="off" placeholder="Read your reports" /></FormField>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="editing = null">Cancel</Button><Button type="submit" :disabled="busy || !editing.name.trim() || !editing.description.trim()">Save</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
