import { defineStore } from 'pinia'
import type { AgentRequest } from '~/types/api'
import { messageOf } from '~/utils/errors'

const OPEN = ['waiting', 'queued']

/** The changes agents asked for: the page shows them, the navigation how many wait. */
export const useRequestsStore = defineStore('requests', () => {
  const items = ref<AgentRequest[]>([])
  const loading = ref(false)
  const error = ref<string | null>(null)
  const open = computed(() => items.value.filter(({ status }) => OPEN.includes(status)))
  const past = computed(() => items.value.filter(({ status }) => !OPEN.includes(status)))
  const waiting = computed(() => open.value.length)

  async function load() {
    if (loading.value) return
    loading.value = true
    try {
      items.value = await useApi().agents.requests()
      error.value = null
    } catch (e) {
      error.value = messageOf(e)
    } finally {
      loading.value = false
    }
  }

  return { items, loading, error, open, past, waiting, load }
})
