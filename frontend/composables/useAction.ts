import { toast } from 'vue-sonner'
import { ref } from 'vue'
import { ApiError } from '~/types/api'
import { messageOf } from '~/utils/errors'

/**
 * Runs one change at a time. A refusal about a field lands in `errors` beside that field, any other in a toast, or in
 * `failure` when the caller shows it itself (`inline`).
 */
export function useAction({ inline = false } = {}) {
  const busy = ref(false)
  const errors = ref<Record<string, string>>({})
  const failure = ref<string | null>(null)

  /** Whether *work* succeeded; `done` is the toast that says so. `fields` names the fields the form shows. */
  async function run(work: () => Promise<unknown>, { failed, done, fields = [] }: { failed: string; done?: string; fields?: string[] }): Promise<boolean> {
    if (busy.value) return false
    busy.value = true
    clear()
    try {
      await work()
      if (done) toast.success(done)
      return true
    } catch (error) {
      const refused = error instanceof ApiError ? error.fields : {}
      errors.value = Object.fromEntries(Object.entries(refused).filter(([name]) => fields.includes(name)))
      if (Object.keys(errors.value).length === 0) {
        if (inline) failure.value = messageOf(error)
        else toast.error(failed, { description: messageOf(error) })
      }
      return false
    } finally {
      busy.value = false
    }
  }

  function clear() {
    errors.value = {}
    failure.value = null
  }

  return { busy, errors, failure, run, clear }
}
