/** The open tab, kept in the address as `?tab=`. An unknown one opens the first. */
export function useTab<T extends string>(tabs: () => readonly T[]) {
  const route = useRoute()
  const router = useRouter()
  return computed<T>({
    get: () => tabs().find((name) => name === route.query.tab) ?? tabs()[0]!,
    set: (tab) => void router.replace({ query: { ...route.query, tab } }),
  })
}
