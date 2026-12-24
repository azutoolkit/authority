<script setup lang="ts">
import type { Provider } from '~/types/api'

const session = useSessionStore()
const api = useApi()
const { data: providers, error, load } = useLoad(() => api.providers.list())
const { run } = useAction()
const editing = ref<Provider | null>(null)

async function remove(provider: Provider) {
  await run(() => api.providers.remove(provider.name), { failed: 'Could not remove it', done: `${provider.label} removed` })
  await load()
}
</script>

<template>
  <FailureNote :message="error" @retry="load" />
  <Card v-if="!error">
    <CardHeader><CardTitle>Other providers</CardTitle><CardDescription>People may sign in with an account they have elsewhere. An existing account here is never joined by its email address: its owner connects it.</CardDescription></CardHeader>
    <CardContent>
      <Skeleton v-if="!providers" class="h-40 w-full" />
      <ul v-else class="divide-y">
        <li v-for="provider in providers" :key="provider.name" class="flex flex-wrap items-center gap-3 py-3 first:pt-0 last:pb-0">
          <span class="min-w-32 flex-1 text-sm font-medium">{{ provider.label }}</span>
          <StatusBadge v-if="provider.configured" :status="provider.enabled ? 'enabled' : 'disabled'" /><Badge v-else variant="muted">not set up</Badge>
          <span v-if="session.isAdmin" class="flex gap-2">
            <Button size="sm" variant="outline" :aria-label="`${provider.configured ? 'Change' : 'Set up'} ${provider.label}`" @click="editing = provider">{{ provider.configured ? 'Change' : 'Set up' }}</Button>
            <ConfirmButton v-if="provider.configured" size="sm" :title="`Remove ${provider.label}?`" description="Its button disappears from the sign-in page and its secret is deleted. People who only sign in with it need a password first." action="Remove" :label="`Remove ${provider.label}`" @confirm="remove(provider)">Remove</ConfirmButton>
          </span>
        </li>
      </ul>
    </CardContent>
  </Card>
  <ProviderDialog v-model="editing" @saved="load" />
</template>
