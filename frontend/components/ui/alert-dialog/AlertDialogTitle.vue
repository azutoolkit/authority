<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { AlertDialogTitle, useForwardProps, type AlertDialogTitleProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<AlertDialogTitleProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <AlertDialogTitle v-bind="forwarded" :class="cn('text-lg font-semibold', props.class)"><slot /></AlertDialogTitle>
</template>
