/** Milliseconds since the epoch, refreshed every few seconds, for "5m ago". */
export function useClock(everyMs = 10_000) {
  const now = ref(Date.now())
  useIntervalFn(() => (now.value = Date.now()), everyMs)
  return now
}
