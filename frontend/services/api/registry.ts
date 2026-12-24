import type { AuthorityApi } from './contract'

let current: AuthorityApi | null = null

/** Installs the backend the console talks to (the plugin does this once; tests install a mock). */
export function setApi(api: AuthorityApi): void {
  current = api
}

export function getApi(): AuthorityApi {
  if (!current) throw new Error('No API: install a driver with setApi() first')
  return current
}
