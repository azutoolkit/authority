<script setup lang="ts">
import { DESTINATIONS } from '~/utils/navigation'

defineProps<{ collapsed?: boolean }>()
const emit = defineEmits<{ navigate: [] }>()
const route = useRoute()
const session = useSessionStore()
const requests = useRequestsStore()
const looks = useDashboardRequestsStore()
// Whoever may approve or ask to look at production may have no role here at all
const open = (to: string) => session.isViewer || (to === '/production-access' && looks.items.length > 0)
const items = computed(() => DESTINATIONS.filter((item) => item.own || (open(item.to) && !session.enrolling)))
const waiting = (to: string) => (to === '/agents' ? requests.waiting : to === '/production-access' ? looks.toDecide.length : 0)
const active = (to: string) => (to === '/' ? route.path === '/' : route.path === to || route.path.startsWith(`${to}/`))
</script>

<template>
  <nav aria-label="Main" class="flex flex-col gap-1" :class="collapsed ? 'px-2 pt-3' : 'px-3 py-3'">
    <template v-for="item in items" :key="item.to">
      <p v-if="item.section && !collapsed" class="px-2 pb-1.5 pt-4 text-[11px] font-semibold uppercase tracking-[.1em] text-muted-foreground first:pt-1">{{ item.section }}</p>
      <div v-else-if="item.section && item.to !== '/'" class="mx-2 my-1.5 border-t" aria-hidden="true" />
      <NuxtLink
        :to="item.to"
        :aria-current="active(item.to) ? 'page' : undefined"
        :title="collapsed ? item.label : undefined"
        class="console-nav-link flex h-9 items-center gap-3 rounded-md border border-transparent text-[13px] outline-none focus-visible:ring-2 focus-visible:ring-ring"
        :class="[active(item.to) ? 'font-medium text-foreground' : 'text-muted-foreground hover:text-foreground', collapsed ? 'justify-center px-0' : 'px-3']"
        @click="emit('navigate')"
      >
        <component :is="item.icon" class="size-4 shrink-0" aria-hidden="true" />
        <span :class="collapsed ? 'sr-only' : ''">{{ item.label }}</span>
        <Badge v-if="waiting(item.to) && !collapsed" variant="warning" class="ml-auto">{{ waiting(item.to) }}<span class="sr-only"> waiting</span></Badge>
      </NuxtLink>
    </template>
  </nav>
</template>
