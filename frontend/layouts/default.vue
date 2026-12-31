<script setup lang="ts">
import { ChevronsLeft, ChevronsRight, FlaskConical, LogOut, Menu, Moon, Search, Sun } from 'lucide-vue-next'

const ui = useUiStore()
const session = useSessionStore()
const requests = useRequestsStore()
const looks = useDashboardRequestsStore()
const colorMode = useColorMode()
const mock = useRuntimeConfig().public.mockMode
const mobileNav = ref(false)
const dark = computed(() => colorMode.value !== 'light')
const toggleTheme = () => (colorMode.preference = dark.value ? 'light' : 'dark')
// The numbers beside Agents and Production access in the navigation
const count = () => {
  if (session.enrolling) return
  if (session.isViewer) void requests.load()
  void looks.load()
}
onMounted(count)
useIntervalFn(count, 60_000)
// The page behind it asks once more, so that no other website can sign people out
const SIGN_OUT = '/oauth/logout'
</script>

<template>
  <div class="flex min-h-dvh bg-background text-foreground">
    <a href="#main" class="sr-only z-[60] rounded-md bg-primary px-3 py-2 text-primary-foreground focus:not-sr-only focus:fixed focus:left-3 focus:top-3">Skip to content</a>

    <aside class="console-sidebar sticky top-0 hidden h-dvh shrink-0 flex-col border-r md:flex" :class="ui.sidebarCollapsed ? 'w-[4.5rem]' : 'w-60'">
      <div class="flex h-16 shrink-0 items-center gap-2.5 border-b" :class="ui.sidebarCollapsed ? 'justify-center' : 'px-5'">
        <BrandMark class="size-7 shrink-0" />
        <span v-if="!ui.sidebarCollapsed" class="text-[15px] font-semibold tracking-tight">Authority</span>
      </div>
      <NavLinks :collapsed="ui.sidebarCollapsed" class="min-h-0 flex-1 overflow-y-auto" />
      <div class="shrink-0 border-t p-3">
        <p v-if="!ui.sidebarCollapsed && session.me" class="mb-2 truncate px-3 font-mono text-[11px] text-muted-foreground" :title="session.me.server.issuer">{{ session.me.server.version }}</p>
        <Button variant="ghost" size="sm" class="w-full text-xs text-muted-foreground" :class="ui.sidebarCollapsed ? 'justify-center px-0' : 'justify-start'" :aria-label="ui.sidebarCollapsed ? 'Expand the sidebar' : 'Collapse the sidebar'" @click="ui.sidebarCollapsed = !ui.sidebarCollapsed">
          <component :is="ui.sidebarCollapsed ? ChevronsRight : ChevronsLeft" /><span v-if="!ui.sidebarCollapsed">Collapse</span>
        </Button>
      </div>
    </aside>

    <div class="flex min-w-0 flex-1 flex-col">
      <aside v-if="mock" aria-label="Mode" class="flex items-center justify-center gap-2 border-b border-warning/20 bg-card px-4 py-1.5 text-xs">
        <FlaskConical class="size-3.5 shrink-0 text-warning" aria-hidden="true" /> Mock mode: everything here is made up.
      </aside>

      <header class="console-shell-header sticky top-0 z-30 flex h-16 items-center gap-2.5 px-4 md:px-7">
        <Sheet v-model:open="mobileNav">
          <SheetTrigger as-child><Button variant="ghost" size="icon" class="md:hidden" aria-label="Open navigation"><Menu /></Button></SheetTrigger>
          <SheetContent side="left" class="console-sidebar p-0" :aria-describedby="undefined">
            <SheetTitle class="flex h-16 items-center gap-2.5 border-b px-5 text-[15px]"><BrandMark class="size-7" /> Authority</SheetTitle>
            <NavLinks @navigate="mobileNav = false" />
          </SheetContent>
        </Sheet>

        <Button variant="outline" size="sm" class="h-9 min-w-0 flex-1 justify-start border-input text-xs text-muted-foreground sm:w-64 sm:flex-none" @click="ui.commandOpen = true">
          <Search class="size-3.5 shrink-0" /><span class="truncate">Search…</span>
          <kbd class="ml-auto hidden rounded border bg-card px-1.5 py-0.5 font-mono text-[10px] sm:inline">⌘K</kbd>
        </Button>

        <div class="ml-auto flex shrink-0 items-center gap-1 sm:gap-2">
          <NuxtLink v-if="session.me" to="/account" class="hidden max-w-56 truncate rounded-md px-1 text-xs text-muted-foreground hover:text-foreground lg:block">{{ session.me.user.email }}</NuxtLink>
          <Badge v-if="session.me" :variant="session.isAdmin ? 'active' : 'muted'" class="hidden sm:inline-flex" data-testid="role-badge">{{ roleName(session.role) }}</Badge>
          <Button variant="ghost" size="icon" class="text-muted-foreground" :aria-label="dark ? 'Use the light theme' : 'Use the dark theme'" @click="toggleTheme"><Sun v-if="dark" /><Moon v-else /></Button>
          <Button as="a" :href="SIGN_OUT" variant="ghost" size="icon" class="text-muted-foreground" aria-label="Sign out" title="Sign out"><LogOut /></Button>
        </div>
      </header>

      <main id="main" class="mx-auto w-full max-w-[1400px] flex-1 space-y-6 p-4 outline-none md:p-7" tabindex="-1">
        <slot v-if="session.me" />
        <FailureNote v-else message="The server does not answer." @retry="session.load().catch(() => {})" />
      </main>
    </div>

    <CommandPalette />
    <Toaster />
  </div>
</template>
