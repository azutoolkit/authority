import { defineStore } from 'pinia'
import { computed, ref } from 'vue'
import { getApi } from '~/services/api/registry'
import type { Me, Role } from '~/types/api'

const RANK: Record<Role, number> = { user: 0, viewer: 1, admin: 2, super_admin: 3 }

/** Who is signed in and what they may do. The server decides; the console leaves out or disables what it would refuse. */
export const useSessionStore = defineStore('session', () => {
  const me = ref<Me | null>(null)
  const role = computed<Role>(() => me.value?.user.role ?? 'user')
  const atLeast = (wanted: Role) => RANK[role.value] >= RANK[wanted]

  /** Whether the pages of the server are open, and not only the person's own. */
  const isViewer = computed(() => atLeast('viewer'))
  const isAdmin = computed(() => atLeast('admin'))
  const isSuperAdmin = computed(() => atLeast('super_admin'))
  /** The server asks a second factor of this account and it has none yet: everything else is closed until then. */
  const enrolling = computed(() => !!me.value && me.value.two_factor_required && !me.value.user.two_factor)

  /** Nobody changes themselves here, or someone above them. */
  const manages = (user: { id: string; role: Role }) => isAdmin.value && user.id !== me.value?.user.id && RANK[user.role] <= RANK[role.value]
  /** The roles the caller may give. */
  const grantable = computed(() => (Object.keys(RANK) as Role[]).filter((name) => isAdmin.value && RANK[name] <= RANK[role.value]))

  async function load() {
    me.value = await getApi().me.show()
  }

  return { me, role, isViewer, isAdmin, isSuperAdmin, enrolling, manages, grantable, load }
})
