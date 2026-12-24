<script setup lang="ts">
import type { HTMLAttributes } from 'vue'
import { AlertDialogAction, type AlertDialogActionProps } from 'reka-ui'
import { cn } from '~/utils/cn'
import { buttonVariants, type ButtonVariants } from '../button'

const props = defineProps<AlertDialogActionProps & { variant?: ButtonVariants['variant']; class?: HTMLAttributes['class'] }>()
</script>

<template>
  <AlertDialogAction :class="cn(buttonVariants({ variant: variant ?? 'destructive' }), props.class)"><slot /></AlertDialogAction>
</template>
