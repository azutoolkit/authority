<script setup lang="ts">
import { Copy } from 'lucide-vue-next'

/** Shows a secret the one time the server gives it. */
defineProps<{ secret: string | null; title: string; description: string }>()
defineEmits<{ done: [] }>()
const copy = useCopy()
</script>

<template>
  <Dialog :open="secret !== null" @update:open="(open) => !open && $emit('done')">
    <DialogContent @interact-outside.prevent>
      <DialogHeader><DialogTitle>{{ title }}</DialogTitle><DialogDescription>{{ description }}</DialogDescription></DialogHeader>
      <code class="block break-all rounded-lg border bg-muted p-3 font-mono text-xs" data-testid="secret">{{ secret }}</code>
      <slot />
      <DialogFooter>
        <Button variant="outline" @click="copy(secret ?? '', 'Secret')"><Copy /> Copy</Button>
        <Button @click="$emit('done')">I have saved it</Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
