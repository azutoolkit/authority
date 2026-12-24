import { createHttp, type Http } from '~/services/api/http'
import { createLiveDriver } from '~/services/api/liveDriver'
import { setApi } from '~/services/api/registry'
import { ApiError, ROLES, type Role } from '~/types/api'
import { signInAddress } from '~/utils/signIn'

/** Picks the backend once at the start, and reads who is signed in before the first page is drawn. */
export default defineNuxtPlugin(async () => {
  const router = useRouter()
  const { mockMode, mockRole } = useRuntimeConfig().public
  const session = useSessionStore()

  if (mockMode) {
    const wanted = new URLSearchParams(location.search).get('role') ?? String(mockRole)
    // Imported on demand: the console people use does not carry the made-up data
    const { createMockDriver } = await import('~/services/api/mockDriver')
    setApi(createMockDriver({ role: ROLES.find((role) => role === wanted) as Role | undefined }))
  } else {
    const http = createHttp('')
    const guarded: Http = async (method, path, options) => {
      try {
        return await http(method, path, options)
      } catch (error) {
        // The session ended: sign in and come back to this page
        if (error instanceof ApiError && error.unauthenticated) location.assign(signInAddress(location))
        // The server began to ask a second factor while this page was open
        if (error instanceof ApiError && error.twoFactorRequired) {
          await session.load().catch(() => {})
          void router.replace('/account?tab=security')
        }
        throw error
      }
    }
    setApi(createLiveDriver(guarded))
  }
  await session.load().catch(() => {}) // the layout says that the server does not answer
})
