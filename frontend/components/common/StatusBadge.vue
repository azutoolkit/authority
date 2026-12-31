<script setup lang="ts">
import { Ban, CheckCircle2, CircleDashed, Lock, XCircle } from 'lucide-vue-next'
import type { Component } from 'vue'
import type { BadgeVariants } from '~/components/ui/badge'

const props = defineProps<{ status: string }>()

// Colour never carries the meaning alone: every status has an icon and a word too.
const STATUSES: Record<string, { variant: BadgeVariants['variant']; icon: Component }> = {
  active: { variant: 'success', icon: CheckCircle2 },
  enabled: { variant: 'success', icon: CheckCircle2 },
  ok: { variant: 'success', icon: CheckCircle2 },
  locked: { variant: 'warning', icon: Lock },
  refused: { variant: 'warning', icon: Ban },
  disabled: { variant: 'muted', icon: Ban },
  failed: { variant: 'danger', icon: XCircle },
  done: { variant: 'success', icon: CheckCircle2 },
  waiting: { variant: 'warning', icon: CircleDashed },
  declined: { variant: 'muted', icon: Ban },
  revoked: { variant: 'muted', icon: Ban },
  pending: { variant: 'muted', icon: CircleDashed },
}
const view = computed(() => STATUSES[props.status] ?? { variant: 'muted' as const, icon: CircleDashed })
</script>

<template>
  <Badge :variant="view.variant"><component :is="view.icon" aria-hidden="true" /> {{ status }}</Badge>
</template>
