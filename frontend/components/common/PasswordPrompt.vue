<script setup lang="ts">
/** Asks for the password before a change that protects the account. Someone without one is asked to sign in again by the server instead. The slot is for more fields. */
const open = defineModel<boolean>('open', { required: true })
const props = defineProps<{ title: string; description: string; action: string; destructive?: boolean; work: (password: string) => Promise<unknown>; done?: string }>()
const emit = defineEmits<{ finished: [] }>()
const session = useSessionStore()
const { busy, failure, run, clear } = useAction({ inline: true })
const password = ref('')
const id = useId()
const needed = computed(() => session.me?.password_needed ?? true)
watch(open, () => (clear(), (password.value = '')))

async function go() {
  if (!(await run(() => props.work(password.value), { failed: props.title, done: props.done }))) return
  open.value = false
  emit('finished')
}
</script>

<template>
  <Dialog v-model:open="open">
    <DialogContent>
      <DialogHeader><DialogTitle>{{ title }}</DialogTitle><DialogDescription>{{ description }}</DialogDescription></DialogHeader>
      <form class="space-y-4" @submit.prevent="go">
        <slot />
        <FormField v-if="needed" :id="id" v-slot="{ field }" label="Your password"><Input v-bind="field" v-model="password" type="password" autocomplete="current-password" required /></FormField>
        <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
        <DialogFooter><Button type="button" variant="outline" @click="open = false">Cancel</Button><Button type="submit" :variant="destructive ? 'destructive' : 'default'" :disabled="busy || (needed && !password)">{{ action }}</Button></DialogFooter>
      </form>
    </DialogContent>
  </Dialog>
</template>
