import type { Page, Paging } from '~/types/api'
import { createLatest } from '~/utils/latest'
import { messageOf } from '~/utils/errors'
import { mergeQuery, readQuery } from '~/utils/query'

/**
 * A list whose filters live in the address, so that a link, a reload and the back button keep them. `form` is what the
 * person edits; `apply` puts it in the address, and the address is what is read.
 */
export function useList<T extends { id: string }, K extends string>(names: readonly K[], read: (filter: Partial<Record<K, string>> & Paging) => Promise<Page<T>>) {
  const route = useRoute()
  const router = useRouter()
  const path = route.path
  const items = shallowRef<T[]>([])
  const cursor = ref<string | null>(null)
  const loading = ref(true)
  const error = ref<string | null>(null)
  const begin = createLatest()

  const filter = computed(() => readQuery(route.query, names))
  const form = reactive(Object.fromEntries(names.map((name) => [name, filter.value[name] ?? '']))) as Record<K, string>
  const filtered = computed(() => Object.keys(filter.value).length > 0)

  async function load(more = false) {
    const current = begin()
    loading.value = true
    try {
      const page = await read({ ...filter.value, cursor: more ? cursor.value : null })
      if (!current()) return
      items.value = more ? [...items.value, ...page.items] : page.items
      cursor.value = page.next_cursor
      error.value = null
    } catch (e) {
      if (!current()) return
      if (!more) items.value = []
      error.value = messageOf(e)
    } finally {
      if (current()) loading.value = false
    }
  }

  const apply = () => router.push({ query: mergeQuery(route.query, names, form) })
  const reset = () => {
    for (const name of names) form[name] = '' as Record<K, string>[K]
    return apply()
  }
  /** Shows a changed record in its place; `null` takes it out. */
  const replace = (id: string, record: T | null) => (items.value = items.value.flatMap((item) => (item.id === id ? (record ? [record] : []) : [item])))

  onMounted(() => load())
  watch(filter, (value, before) => {
    // Leaving the page empties the query too: nothing is read then
    if (route.path !== path || JSON.stringify(value) === JSON.stringify(before)) return
    for (const name of names) form[name] = (value[name] ?? '') as Record<K, string>[K]
    void load()
  })

  return { items, cursor, loading, error, form, filter, filtered, load, apply, reset, replace }
}
