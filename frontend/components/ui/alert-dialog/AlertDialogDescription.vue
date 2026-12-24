<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { AlertDialogDescription, useForwardProps, type AlertDialogDescriptionProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<AlertDialogDescriptionProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <AlertDialogDescription v-bind="forwarded" :class="cn('text-sm text-muted-foreground', props.class)"><slot /></AlertDialogDescription>
</template>
