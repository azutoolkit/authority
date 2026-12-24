/** What a tool that changes something does, for the person who decides. */
const TOOLS: Record<string, string> = {
  users_invite: 'Invite someone',
  users_unlock: 'Unlock an account',
  users_end_sessions: 'Sign an account out everywhere',
  applications_disable: 'Disable an application',
}

export const toolName = (tool: string) => TOOLS[tool] ?? tool

/** The arguments of a call that say more than the record it is about, as facts. */
export function argumentFacts(args: Record<string, unknown>): { key: string; label: string; value: string }[] {
  return Object.entries(args).filter(([name]) => name !== 'id').map(([name, value]) => ({ key: name, label: name.charAt(0).toUpperCase() + name.slice(1).replaceAll('_', ' '), value: typeof value === 'string' ? value : JSON.stringify(value) }))
}

/** What an MCP client needs to reach the server with a token, as most of them keep it. */
export const clientConfig = (issuer: string, token: string) =>
  JSON.stringify({ mcpServers: { authority: { type: 'http', url: `${issuer.replace(/\/$/, '')}/mcp`, headers: { Authorization: `Bearer ${token}` } } } }, null, 2)
