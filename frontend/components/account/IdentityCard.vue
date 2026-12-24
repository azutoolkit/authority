<script setup lang="ts">
import type { Identity } from '~/types/api'

const api = useApi()
const now = useClock()
const { data: identities, error, load } = useLoad(() => api.me.identities())
const removing = ref<Identity | null>(null)
</script>

<template>
  <Card>
    <CardHeader><CardTitle>Other ways to sign in</CardTitle><CardDescription>Accounts elsewhere that sign you in here.</CardDescription></CardHeader>
    <CardContent class="space-y-4">
      <FailureNote :message="error" @retry="load" />
      <ul v-if="identities?.length" class="divide-y">
        <li v-for="identity in identities" :key="identity.id" class="flex flex-wrap items-center gap-3 py-3 first:pt-0">
          <span class="min-w-40 flex-1"><span class="block text-sm font-medium">{{ identity.label }}</span><span class="block break-words text-xs text-muted-foreground">{{ identity.email }} · used {{ formatRelative(identity.last_used_at, now) }}</span></span>
          <Button size="sm" variant="outline" :aria-label="`Disconnect ${identity.label}`" @click="removing = identity">Disconnect</Button>
        </li>
      </ul>
      <p v-else-if="identities" class="text-sm text-muted-foreground">None yet.</p>
      <Button as="a" href="/" variant="link" size="sm" class="px-0">Connect another provider</Button>
    </CardContent>
  </Card>
  <PasswordPrompt :open="removing !== null" :title="`Disconnect ${removing?.label}?`" description="It no longer signs you in here." action="Disconnect" destructive done="Disconnected" :work="(password) => api.me.disconnect(removing!.id, password)" @update:open="(open) => !open && (removing = null)" @finished="load" />
</template>
