/** Someone who still has to set up a second factor gets only the page to do it; someone without a role in the console gets their own account. The server enforces both. */
export default defineNuxtRouteMiddleware((to) => {
  const session = useSessionStore()
  if (!session.me) return
  if (session.enrolling) {
    if (to.path !== '/account' || to.query.tab !== 'security') return navigateTo('/account?tab=security')
  } else if (to.path === '/' && !session.isViewer) return navigateTo('/account')
})
