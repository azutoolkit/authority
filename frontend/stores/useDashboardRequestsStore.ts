import { defineStore } from 'pinia'
import type { DashboardRequest } from '~/types/api'
import { messageOf } from '~/utils/errors'

const OPEN = ['waiting', 'active']

/** Who asked to look at a deployment, as far as the caller may see: the page shows them, the navigation how many wait for the caller. */
export const useDashboardRequestsStore = defineStore('dashboard-requests', () => {
  const items = ref<DashboardRequest[]>([])
  const loading = ref(false)
  const error = ref<string | null>(null)
  const open = computed(() => items.value.filter(({ status }) => OPEN.includes(status)))
  const past = computed(() => items.value.filter(({ status }) => !OPEN.includes(status)))
  const toDecide = computed(() => items.value.filter((request) => request.can_decide))

  async function load() {
    if (loading.value) return
    loading.value = true
    try {
      items.value = await useApi().dashboards.requests()
      error.value = null
    } catch (e) {
      error.value = messageOf(e)
    } finally {
      loading.value = false
    }
  }

  return { items, loading, error, open, past, toDecide, load }
})
