<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { DialogClose, DialogContent, DialogOverlay, DialogPortal, useForwardPropsEmits, type DialogContentEmits, type DialogContentProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { X } from 'lucide-vue-next'
import { cn } from '~/utils/cn'

type Side = 'left' | 'right' | 'bottom'
const props = withDefaults(defineProps<DialogContentProps & { side?: Side; class?: HTMLAttributes['class'] }>(), { side: 'right' })
const emits = defineEmits<DialogContentEmits>()
const forwarded = useForwardPropsEmits(reactiveOmit(props, 'class', 'side'), emits)
const sides: Record<Side, string> = {
  right: 'inset-y-0 right-0 h-full w-full sm:max-w-xl border-l',
  left: 'inset-y-0 left-0 h-full w-72 border-r',
  bottom: 'inset-x-0 bottom-0 max-h-[85vh] border-t',
}
</script>

<template>
  <DialogPortal>
    <DialogOverlay class="fixed inset-0 z-50 bg-black/50 data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0" />
    <DialogContent
      v-bind="forwarded"
      :class="cn('app-glass fixed z-50 flex flex-col gap-4 data-[state=open]:animate-in data-[state=closed]:animate-out data-[state=closed]:fade-out-0 data-[state=open]:fade-in-0', sides[side], props.class)"
    >
      <slot />
      <DialogClose class="absolute right-4 top-4 rounded-sm opacity-70 hover:opacity-100 focus-visible:ring-2 focus-visible:ring-ring outline-none">
        <X class="size-4" /><span class="sr-only">Close</span>
      </DialogClose>
    </DialogContent>
  </DialogPortal>
</template>
