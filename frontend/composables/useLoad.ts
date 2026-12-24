import { createLatest } from '~/utils/latest'
import { messageOf } from '~/utils/errors'

/** Something read from the server: loading, there, or failed. A newer read wins over an older one that answers late. */
export function useLoad<T>(read: () => Promise<T>, { immediate = true } = {}) {
  const data = shallowRef<T | null>(null)
  const loading = ref(immediate)
  const error = ref<string | null>(null)
  const begin = createLatest()

  async function load() {
    const current = begin()
    loading.value = true
    try {
      const value = await read()
      if (!current()) return
      data.value = value
      error.value = null
    } catch (e) {
      if (current()) error.value = messageOf(e)
    } finally {
      if (current()) loading.value = false
    }
  }
  if (immediate) onMounted(load)
  return { data, loading, error, load }
}
