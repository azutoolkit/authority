/** The sign-in page, which comes back to where the person was. */
export function signInAddress({ pathname, search }: { pathname: string; search: string }): string {
  return `/sign-in?${new URLSearchParams({ return_to: pathname + search })}`
}
