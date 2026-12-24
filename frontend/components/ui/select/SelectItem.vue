<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { SelectItem, SelectItemIndicator, SelectItemText, useForwardProps, type SelectItemProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { Check } from 'lucide-vue-next'
import { cn } from '~/utils/cn'

const props = defineProps<SelectItemProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <SelectItem v-bind="forwarded" :class="cn('relative flex w-full cursor-default select-none items-center gap-2 rounded-md py-1.5 pl-2 pr-8 text-sm outline-none data-[highlighted]:bg-accent data-[highlighted]:text-accent-foreground data-[disabled]:pointer-events-none data-[disabled]:opacity-50', props.class)">
    <span class="absolute right-2 flex size-3.5 items-center justify-center">
      <SelectItemIndicator><Check class="size-4" /></SelectItemIndicator>
    </span>
    <SelectItemText><slot /></SelectItemText>
  </SelectItem>
</template>
