import { AppWindow, Plus, UserRound } from 'lucide-vue-next'
import type { Component } from 'vue'
import { DESTINATIONS } from '~/utils/navigation'

export interface Command {
  id: string
  label: string
  hint?: string
  icon: Component
  group: 'Go to' | 'Actions' | 'Users' | 'Applications'
  to: string
}

/** What the command palette offers: the pages and actions of the caller's role, and people and applications found on the server. */
export function useCommands() {
  const session = useSessionStore()

  const commands = computed<Command[]>(() => [
    ...DESTINATIONS.filter((page) => page.own || session.isViewer).map((page): Command => ({ id: page.to, label: page.label, icon: page.icon, group: 'Go to', to: page.to })),
    ...(session.isAdmin
      ? [
          { id: 'invite', label: 'Invite someone', icon: Plus, group: 'Actions' as const, to: '/users?invite=yes' },
          { id: 'agent-token', label: 'Make a token for an agent', icon: Plus, group: 'Actions' as const, to: '/agents?tab=tokens&new=yes' },
          { id: 'register', label: 'Register an application', icon: Plus, group: 'Actions' as const, to: '/clients/new' },
        ]
      : []),
  ])

  async function find(q: string): Promise<Command[]> {
    if (!session.isViewer) return []
    const api = useApi()
    const [users, clients] = await Promise.all([api.users.list({ q, limit: 5 }), api.clients.list({ q, limit: 5 })])
    return [
      ...users.items.map((user): Command => ({ id: user.id, label: user.name, hint: user.email, icon: UserRound, group: 'Users', to: `/users/${user.id}` })),
      ...clients.items.map((client): Command => ({ id: client.id, label: client.name, icon: AppWindow, group: 'Applications', to: `/clients/${client.id}` })),
    ]
  }

  return { commands, find }
}
