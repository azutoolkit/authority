<script setup lang="ts">
import type { AgentRequest } from '~/types/api'

/** A change that waits for a person: what would happen, to whom, and who asks. */
const props = defineProps<{ request: AgentRequest; canDecide: boolean }>()
const emit = defineEmits<{ decided: [] }>()
const now = useClock()
const { busy, run } = useAction()
const declining = ref(false)
const note = ref('')
const id = useId()

async function decide(allow: boolean) {
  const done = allow ? 'Allowed: it is being done' : 'Declined'
  if (await run(() => useApi().agents.decide(props.request.id, allow, note.value), { failed: 'Could not decide', done })) declining.value = false
  emit('decided')
}
</script>

<template>
  <Card class="gap-4" role="group" :aria-label="toolName(request.tool)">
    <CardHeader>
      <CardTitle>{{ toolName(request.tool) }}</CardTitle>
      <CardDescription>{{ request.agent ?? 'An agent' }} asks on behalf of {{ request.user?.name ?? 'someone who is gone' }}, <time :datetime="request.asked_at" :title="formatDateTime(request.asked_at)">{{ formatRelative(request.asked_at, now) }}</time></CardDescription>
    </CardHeader>
    <CardContent class="space-y-3">
      <FactList :facts="[...(request.target || request.arguments.id ? [{ key: '$target', label: 'About' }] : []), ...argumentFacts(request.arguments)]">
        <template #$target><RequestTarget :request="request" /></template>
      </FactList>
      <p v-if="request.status === 'queued'" class="text-xs text-muted-foreground">The worker has not taken this up yet.</p>
    </CardContent>
    <CardFooter v-if="canDecide" class="flex-wrap gap-2">
      <Button :disabled="busy || request.status !== 'waiting'" @click="decide(true)">Allow</Button>
      <Button variant="outline" :disabled="busy || request.status !== 'waiting'" @click="declining = true">Decline</Button>
    </CardFooter>
  </Card>

  <Dialog v-model:open="declining">
    <DialogContent>
      <DialogHeader><DialogTitle>Decline this?</DialogTitle><DialogDescription>Nothing changes, and the agent is told that a person declined.</DialogDescription></DialogHeader>
      <form class="space-y-4" @submit.prevent="decide(false)">
        <FormField :id="id" v-slot="{ field }" label="Why" help="Optional. It is kept in the audit log."><Input v-bind="field" v-model="note" maxlength="200" autocomplete="off" /></FormField>
        <DialogFooter><Button type="button" variant="outline" @click="declining = false">Cancel</Button><Button type="submit" :disabled="busy">Decline</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
