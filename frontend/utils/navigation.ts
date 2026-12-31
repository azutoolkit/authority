import { Activity, AppWindow, Bot, Fingerprint, KeyRound, LayoutDashboard, MonitorSmartphone, ScrollText, Settings, UserRound, Users } from 'lucide-vue-next'
import type { Component } from 'vue'

export interface Destination {
  to: string
  label: string
  icon: Component
  /** The heading this one begins. */
  section?: string
  /** Everyone may open it, whatever their role. */
  own?: boolean
}

export const DESTINATIONS: Destination[] = [
  { to: '/', label: 'Overview', icon: LayoutDashboard, section: 'Server' },
  { to: '/users', label: 'Users', icon: Users },
  { to: '/clients', label: 'Applications', icon: AppWindow },
  { to: '/scopes', label: 'Scopes', icon: KeyRound },
  { to: '/sessions', label: 'Sessions', icon: MonitorSmartphone },
  { to: '/consents', label: 'Permissions', icon: Fingerprint },
  { to: '/agents', label: 'Agents', icon: Bot },
  { to: '/production-access', label: 'Production access', icon: Activity },
  { to: '/audit', label: 'Audit log', icon: ScrollText },
  { to: '/settings', label: 'Settings', icon: Settings },
  { to: '/account', label: 'Your account', icon: UserRound, section: 'You', own: true },
]
