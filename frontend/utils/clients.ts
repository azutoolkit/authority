import type { Client, ClientInput } from '~/types/api'
import { lines } from './format'

/** An application as its form holds it: addresses as text, one on each line. */
export interface ClientForm {
  name: string
  description: string
  homepage_uri: string
  logo_uri: string
  confidential: boolean
  redirect_uris: string
  post_logout_redirect_uris: string
  grant_types: string[]
  scopes: string[]
}

export const CLIENT_FIELDS = ['name', 'description', 'homepage_uri', 'logo_uri', 'redirect_uris', 'post_logout_redirect_uris', 'grant_types', 'scopes']

/** What each kind of application starts from. */
export const CLIENT_KINDS = [
  { id: 'web', label: 'Web application', help: 'Runs on a server that can keep a secret.', confidential: true, grant_types: ['authorization_code', 'refresh_token'], scopes: ['openid', 'profile', 'email'] },
  { id: 'public', label: 'Browser or mobile app', help: 'Runs on the person’s device, so it has no secret.', confidential: false, grant_types: ['authorization_code', 'refresh_token'], scopes: ['openid', 'profile', 'email'] },
  { id: 'device', label: 'Device or command line', help: 'Shows a code that the person types on their phone.', confidential: false, grant_types: ['urn:ietf:params:oauth:grant-type:device_code', 'refresh_token'], scopes: ['openid', 'profile'] },
  { id: 'machine', label: 'Machine to machine', help: 'Acts for itself, without a person.', confidential: true, grant_types: ['client_credentials'], scopes: [] },
] as const

export function clientForm(client?: Client): ClientForm {
  return {
    name: client?.name ?? '',
    description: client?.description ?? '',
    homepage_uri: client?.homepage_uri ?? '',
    logo_uri: client?.logo_uri ?? '',
    confidential: client?.confidential ?? true,
    redirect_uris: client?.redirect_uris.join('\n') ?? '',
    post_logout_redirect_uris: client?.post_logout_redirect_uris.join('\n') ?? '',
    grant_types: [...(client?.grant_types ?? CLIENT_KINDS[0].grant_types)],
    scopes: [...(client?.scopes ?? CLIENT_KINDS[0].scopes)],
  }
}

export function clientInput(form: ClientForm): ClientInput {
  const text = (value: string) => value.trim() || null
  return {
    name: form.name.trim(),
    description: text(form.description),
    homepage_uri: text(form.homepage_uri),
    logo_uri: text(form.logo_uri),
    confidential: form.confidential,
    redirect_uris: lines(form.redirect_uris),
    post_logout_redirect_uris: lines(form.post_logout_redirect_uris),
    grant_types: [...form.grant_types],
    scopes: [...form.scopes],
  }
}

export const grantLabel = (name: string) => ({
  authorization_code: 'Sign in with a browser',
  refresh_token: 'Stay signed in',
  'urn:ietf:params:oauth:grant-type:device_code': 'Sign in from a device',
  'urn:ietf:params:oauth:grant-type:token-exchange': 'Act for people',
  client_credentials: 'Act for itself',
})[name] ?? name
