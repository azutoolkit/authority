<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { DialogTitle, useForwardProps, type DialogTitleProps } from 'reka-ui'
import { reactiveOmit } from '@vueuse/core'
import { cn } from '~/utils/cn'

const props = defineProps<DialogTitleProps & { class?: HTMLAttributes['class'] }>()
const forwarded = useForwardProps(reactiveOmit(props, 'class'))
</script>

<template>
  <DialogTitle v-bind="forwarded" :class="cn('text-lg font-semibold leading-none', props.class)"><slot /></DialogTitle>
</template>
