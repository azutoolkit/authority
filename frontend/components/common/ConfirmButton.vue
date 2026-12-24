<script setup lang="ts">
import type { ButtonVariants } from '~/components/ui/button'

/** A button that asks first. `typed` must be typed before a change that cannot be undone. */
const props = defineProps<{ title: string; description: string; action: string; typed?: string; variant?: ButtonVariants['variant']; size?: ButtonVariants['size']; harmless?: boolean; disabled?: boolean; label?: string }>()
defineEmits<{ confirm: [] }>()
const open = ref(false)
const text = ref('')
const id = useId()
const ready = computed(() => !props.typed || text.value.trim() === props.typed)
watch(open, () => (text.value = ''))
</script>

<template>
  <AlertDialog v-model:open="open">
    <AlertDialogTrigger as-child><Button :variant="variant ?? 'outline'" :size="size ?? 'default'" :disabled="disabled" :aria-label="label"><slot /></Button></AlertDialogTrigger>
    <AlertDialogContent>
      <AlertDialogHeader><AlertDialogTitle class="break-words">{{ title }}</AlertDialogTitle><AlertDialogDescription>{{ description }}</AlertDialogDescription></AlertDialogHeader>
      <div v-if="typed" class="space-y-1.5">
        <Label :for="id">Type <span class="font-mono">{{ typed }}</span> to go on</Label>
        <Input :id="id" v-model="text" autocomplete="off" spellcheck="false" />
      </div>
      <AlertDialogFooter>
        <AlertDialogCancel>Cancel</AlertDialogCancel>
        <AlertDialogAction :variant="harmless ? 'default' : 'destructive'" :disabled="!ready" @click="$emit('confirm')">{{ action }}</AlertDialogAction>
      </AlertDialogFooter>
    </AlertDialogContent>
  </AlertDialog>
</template>
