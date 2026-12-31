<script setup lang="ts">
import type { DashboardRequest } from '~/types/api'

/** Someone who wants to look at a deployment, or is looking at it. */
const props = defineProps<{ request: DashboardRequest }>()
const emit = defineEmits<{ decided: [] }>()
const session = useSessionStore()
const now = useClock()
const { busy, run } = useAction()
const approving = ref(false)
const refusing = ref(false)
const note = ref('')
const id = useId()
const waiting = computed(() => props.request.status === 'waiting')
const facts = computed(() => [
  { key: 'reason', label: 'Why', value: props.request.reason },
  { key: 'ticket', label: 'Ticket', value: props.request.ticket },
  waiting.value ? { key: 'minutes', label: 'For', value: `${props.request.minutes} minutes` } : { key: 'ends', label: 'Until', value: formatDateTime(props.request.ends_at) },
  ...(props.request.decided_by ? [{ key: 'by', label: 'Let in by', value: props.request.decided_by.name }] : []),
])
watch([approving, refusing], () => (note.value = ''))

async function refuse() {
  if (await run(() => useApi().dashboards.refuse(props.request.id, note.value), { failed: 'Could not refuse it', done: 'Refused' })) refusing.value = false
  emit('decided')
}
async function revoke() {
  await run(() => useApi().dashboards.revoke(props.request.id), { failed: 'Could not end it', done: 'Ended' })
  emit('decided')
}
</script>

<template>
  <Card class="gap-4" role="group" :aria-label="`${request.user.name}, ${request.target.name}`">
    <CardHeader>
      <CardTitle class="flex flex-wrap items-center gap-2">{{ request.target.name }} <StatusBadge :status="request.status" /></CardTitle>
      <CardDescription>{{ request.user.name }} asked <time :datetime="request.asked_at" :title="formatDateTime(request.asked_at)">{{ formatRelative(request.asked_at, now) }}</time></CardDescription>
    </CardHeader>
    <CardContent class="space-y-3">
      <FactList :facts="facts" />
      <p v-if="request.can_decide && !session.me?.user.two_factor" class="text-xs text-muted-foreground">Turn two-factor authentication on under <NuxtLink to="/account?tab=security" class="underline underline-offset-4">your account</NuxtLink> before you approve.</p>
    </CardContent>
    <CardFooter v-if="request.can_decide || request.can_revoke" class="flex-wrap gap-2">
      <template v-if="request.can_decide">
        <Button :disabled="busy || !session.me?.user.two_factor" @click="approving = true">Approve</Button>
        <Button variant="outline" :disabled="busy" @click="refusing = true">Refuse</Button>
      </template>
      <ConfirmButton
        v-else :title="waiting ? 'Take the request back?' : 'End it now?'" :description="waiting ? 'Nobody can approve it afterwards.' : 'The dashboard stops within seconds. To look again, they have to ask again.'"
        :action="waiting ? 'Take it back' : 'End it'" :disabled="busy" @confirm="revoke"
      >{{ waiting ? 'Take it back' : 'End it now' }}</ConfirmButton>
    </CardFooter>
  </Card>

  <PasswordPrompt
    v-model:open="approving" :title="`Let ${request.user.name} look at ${request.target.name}?`" action="Approve" done="Approved"
    :description="`They see requests, errors, jobs and queries of the running deployment for ${request.minutes} minutes, and change nothing. You can end it at any time.`"
    :work="(password: string) => useApi().dashboards.approve(request.id, password, note)" @finished="emit('decided')"
  >
    <FormField :id="`${id}-note`" v-slot="{ field }" label="Note" help="Optional. It is kept in the audit log."><Input v-bind="field" v-model="note" maxlength="200" autocomplete="off" /></FormField>
  </PasswordPrompt>
  <Dialog v-model:open="refusing">
    <DialogContent>
      <DialogHeader><DialogTitle>Refuse this?</DialogTitle><DialogDescription>{{ request.user.name }} is told, and their command line stops waiting.</DialogDescription></DialogHeader>
      <form class="space-y-4" @submit.prevent="refuse">
        <FormField :id="id" v-slot="{ field }" label="Why" help="Optional. They see it here, and it is kept in the audit log."><Input v-bind="field" v-model="note" maxlength="200" autocomplete="off" /></FormField>
        <DialogFooter><Button type="button" variant="outline" @click="refusing = false">Cancel</Button><Button type="submit" :disabled="busy">Refuse</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
