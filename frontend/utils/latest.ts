/**
 * Guards against out-of-order responses: call `begin()` before a request and check the
 * returned function afterwards; it is false once a newer request has started.
 */
export function createLatest(): () => () => boolean {
  let current = 0
  return () => {
    const mine = ++current
    return () => mine === current
  }
}
