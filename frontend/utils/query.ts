type Query = Record<string, unknown>

/** The filters named in an address, without the empty ones. */
export function readQuery<K extends string>(query: Query, names: readonly K[]): Partial<Record<K, string>> {
  return Object.fromEntries(names.flatMap((name) => {
    const value = query[name]
    return typeof value === 'string' && value ? [[name, value]] : []
  })) as Partial<Record<K, string>>
}

/** *query* with the filters replaced by *form*'s; what else it holds, such as the open tab, stays. */
export function mergeQuery<K extends string>(query: Query, names: readonly K[], form: Partial<Record<K, string>>): Record<string, string> {
  const rest = Object.entries(query).filter((entry): entry is [string, string] => typeof entry[1] === 'string' && !names.includes(entry[0] as K))
  const filled = names.flatMap((name) => (form[name]?.trim() ? [[name, form[name]!.trim()]] : []))
  return Object.fromEntries([...rest, ...filled])
}
