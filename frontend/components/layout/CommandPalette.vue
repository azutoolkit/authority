<script setup lang="ts">
import { Search } from 'lucide-vue-next'
import type { Command } from '~/composables/useCommands'
import { createLatest } from '~/utils/latest'

const ui = useUiStore()
const router = useRouter()
const { commands, find } = useCommands()
const query = ref('')
const index = ref(0)
const found = ref<{ query: string; items: Command[] }>({ query: '', items: [] })
const searching = ref(false)
const begin = createLatest()

const typed = computed(() => query.value.trim().toLowerCase())
const results = computed(() => {
  if (!typed.value) return commands.value
  // What the server found counts only while it answers what is typed now
  const remote = found.value.query === typed.value ? found.value.items : []
  return [...commands.value.filter((command) => command.label.toLowerCase().includes(typed.value)), ...remote]
})

watch(typed, (text) => (searching.value = text.length >= 2))
watchDebounced(typed, async (text) => {
  const current = begin()
  if (text.length < 2) return
  const items = await find(text).catch(() => [])
  if (!current()) return
  found.value = { query: text, items }
  searching.value = false
}, { debounce: 200 })
watch([typed, () => ui.commandOpen], () => (index.value = 0))
watch(index, async (at) => {
  await nextTick()
  document.getElementById(`command-${at}`)?.scrollIntoView({ block: 'nearest' })
})

function run(at: number) {
  const command = results.value[at]
  if (!command) return
  ui.commandOpen = false
  query.value = ''
  void router.push(command.to)
}

function onKey(event: KeyboardEvent) {
  if (event.key === 'ArrowDown') index.value = Math.min(index.value + 1, results.value.length - 1)
  else if (event.key === 'ArrowUp') index.value = Math.max(index.value - 1, 0)
  else if (event.key === 'Enter') run(index.value)
  else return
  event.preventDefault()
}

useEventListener('keydown', (event: KeyboardEvent) => {
  if ((event.metaKey || event.ctrlKey) && event.key.toLowerCase() === 'k') {
    event.preventDefault()
    ui.commandOpen = !ui.commandOpen
  }
})
</script>

<template>
  <Dialog v-model:open="ui.commandOpen">
    <DialogContent class="gap-0 p-0 sm:max-w-xl">
      <DialogTitle class="sr-only">Search</DialogTitle>
      <DialogDescription class="sr-only">Type to find a page, a person or an application, then press Enter.</DialogDescription>
      <div class="flex items-center gap-2 border-b px-4 pr-12">
        <Search class="size-4 shrink-0 text-muted-foreground" aria-hidden="true" />
        <input v-model="query" role="combobox" :aria-expanded="results.length > 0" aria-autocomplete="list" aria-controls="commands" :aria-activedescendant="results.length ? `command-${index}` : undefined" aria-label="Search pages, people and applications" placeholder="Search pages, people and applications…" class="h-12 min-w-0 flex-1 bg-transparent text-sm outline-none placeholder:text-muted-foreground" autocomplete="off" spellcheck="false" @keydown="onKey">
      </div>
      <p v-if="results.length === 0" class="px-3 py-6 text-center text-sm text-muted-foreground" role="status">{{ searching ? 'Searching…' : 'Nothing found' }}</p>
      <ul id="commands" role="listbox" aria-label="Results" class="max-h-80 overflow-auto" :class="results.length ? 'p-2' : ''">
        <li v-for="(command, at) in results" :id="`command-${at}`" :key="command.id" role="option" :aria-selected="at === index" class="flex cursor-pointer items-center gap-3 rounded-md px-3 py-2 text-sm aria-selected:bg-accent" @mousemove="index = at" @click="run(at)">
          <component :is="command.icon" class="size-4 shrink-0 text-muted-foreground" aria-hidden="true" />
          <span class="truncate">{{ command.label }}</span>
          <span v-if="command.hint" class="min-w-0 truncate text-xs text-muted-foreground">{{ command.hint }}</span>
          <span class="ml-auto shrink-0 text-xs text-muted-foreground">{{ command.group }}</span>
        </li>
      </ul>
    </DialogContent>
  </Dialog>
</template>
