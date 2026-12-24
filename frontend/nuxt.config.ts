import tailwindcss from '@tailwindcss/vite'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('.', import.meta.url))
// The mark of the site (public/assets/mark.svg) as the tab icon. Inline, so that it works under any base address.
const favicon = `data:image/svg+xml,${encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#ea580c" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 2.5 4 5.5v6c0 4.8 3.3 8.4 8 10 4.7-1.6 8-5.2 8-10v-6z"/><circle cx="12" cy="10" r="2"/><path d="M12 12v4"/></svg>')}`

export default defineNuxtConfig({
  srcDir: '.',
  alias: { '~': root, '@': root },
  compatibilityDate: '2025-07-15',
  // Static files that the server hands out: everything a page shows comes from the API.
  ssr: false,
  telemetry: false,
  devtools: { enabled: false },
  modules: ['@pinia/nuxt', '@vueuse/nuxt', '@nuxtjs/color-mode', 'shadcn-nuxt'],
  css: ['~/assets/css/main.css'],
  components: [{ path: `${root}components`, pathPrefix: false, ignore: ['ui/**'] }],
  imports: { dirs: [`${root}composables`, `${root}stores`, `${root}utils`] },
  vite: {
    // No file is inlined as a data: address, which the server's content policy refuses for fonts
    build: { assetsInlineLimit: 0 },
    plugins: [tailwindcss()],
  },
  colorMode: { preference: 'dark', fallback: 'dark', classSuffix: '', storageKey: 'authority.theme' },
  shadcn: { prefix: '', componentDir: `${root}components/ui` },
  app: {
    baseURL: process.env.NUXT_APP_BASE_URL || '/ui/',
    head: {
      htmlAttrs: { lang: 'en' },
      titleTemplate: '%s · Authority',
      title: 'Console',
      meta: [{ name: 'viewport', content: 'width=device-width, initial-scale=1' }],
      link: [{ rel: 'icon', type: 'image/svg+xml', href: favicon }],
    },
  },
  runtimeConfig: {
    public: {
      // Made-up data in the browser, no server needed (NUXT_PUBLIC_MOCK_MODE)
      mockMode: false,
      // Role of the made-up person; ?role=viewer in the address overrides it (NUXT_PUBLIC_MOCK_ROLE)
      mockRole: 'super_admin',
    },
  },
  typescript: {
    strict: true,
    tsConfig: { compilerOptions: { noUncheckedIndexedAccess: true } },
  },
  nitro: {
    // `pnpm dev` against a running server
    devProxy: { '/api/v1': { target: `${process.env.AUTHORITY_DEV_SERVER || 'http://localhost:4000'}/api/v1` } },
    prerender: { ignore: ['/api/'] },
  },
})
