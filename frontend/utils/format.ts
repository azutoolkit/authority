type Moment = string | null | undefined

export function formatDuration(ms: number): string {
  const seconds = Math.round(ms / 1000)
  if (seconds < 60) return `${seconds}s`
  const minutes = Math.floor(seconds / 60)
  if (minutes < 60) return `${minutes}m`
  const hours = Math.floor(minutes / 60)
  if (hours < 24) return minutes % 60 ? `${hours}h ${minutes % 60}m` : `${hours}h`
  return `${Math.floor(hours / 24)}d`
}

/** How long ago a time was, or how far off it is; `never` stands for no time. */
export function formatRelative(at: Moment, now = Date.now(), never = 'never'): string {
  if (!at) return never
  const delta = now - Date.parse(at)
  if (Math.abs(delta) < 5000) return 'just now'
  return delta >= 0 ? `${formatDuration(delta)} ago` : `in ${formatDuration(-delta)}`
}

/** Local date and time, always in the same width. */
export function formatDateTime(at: Moment, never = 'never'): string {
  if (!at) return never
  const date = new Date(at)
  const two = (n: number) => String(n).padStart(2, '0')
  return `${date.getFullYear()}-${two(date.getMonth() + 1)}-${two(date.getDate())} ${two(date.getHours())}:${two(date.getMinutes())}:${two(date.getSeconds())}`
}

export const formatNumber = (n: number) => new Intl.NumberFormat('en').format(n)

export const plural = (n: number, one: string, many = `${one}s`) => `${formatNumber(n)} ${n === 1 ? one : many}`

export const roleName = (role: string) => ({ user: 'User', viewer: 'Viewer', admin: 'Admin', super_admin: 'Super admin' })[role] ?? role

const METHODS: Record<string, string> = { pwd: 'password', otp: 'code', mfa: 'second factor', fed: 'another provider' }

/** How someone signed in. `mfa` says nothing that `otp` beside it does not. */
export function formatMethods(methods: string[]): string {
  return methods.filter((name) => name !== 'mfa' || !methods.includes('otp')).map((name) => METHODS[name] ?? name).join(' + ')
}

/** Browser and system out of a User-Agent header, as far as it tells. */
export function formatBrowser(agent: string | null): string {
  if (!agent) return 'Unknown browser'
  const browser = [[/Edg\//, 'Edge'], [/OPR\//, 'Opera'], [/Firefox\//, 'Firefox'], [/Chrome\//, 'Chrome'], [/Safari\//, 'Safari']].find(([pattern]) => (pattern as RegExp).test(agent))?.[1]
  const system = [[/iPhone|iPad/, 'iOS'], [/Android/, 'Android'], [/Mac OS X/, 'macOS'], [/Windows/, 'Windows'], [/Linux/, 'Linux']].find(([pattern]) => (pattern as RegExp).test(agent))?.[1]
  if (!browser) return agent.slice(0, 40)
  return system ? `${browser} on ${system}` : String(browser)
}

/** The lines of a text field that hold something. */
export const lines = (text: string) => text.split('\n').map((line) => line.trim()).filter(Boolean)
