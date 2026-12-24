<script setup lang="ts" generic="T extends { id: string | null }">
import type { Component } from 'vue'

export interface Column {
  key: string
  label: string
  class?: string
  /** The heading is only for screen readers. */
  hidden?: boolean
}

/** A list as a table: placeholders while it is read, a message when there is nothing, a slot `cell-<key>` per column. */
const props = defineProps<{ columns: Column[]; rows: T[]; loading?: boolean; label: string; empty: string; emptyHelp?: string; emptyIcon?: Component }>()
const waiting = computed(() => props.loading && props.rows.length === 0)
</script>

<template>
  <Card class="overflow-hidden py-0" :aria-busy="loading || undefined">
    <Table v-if="waiting || rows.length" :aria-label="label">
      <TableHeader>
        <TableRow class="hover:bg-transparent">
          <TableHead v-for="column in columns" :key="column.key" :class="column.class"><span :class="column.hidden ? 'sr-only' : ''">{{ column.label }}</span></TableHead>
        </TableRow>
      </TableHeader>
      <TableBody>
        <template v-if="waiting">
          <TableRow v-for="row in 5" :key="row"><TableCell v-for="column in columns" :key="column.key"><Skeleton class="h-5 w-full" /></TableCell></TableRow>
        </template>
        <template v-else>
          <TableRow v-for="row in rows" :key="row.id ?? JSON.stringify(row)">
            <TableCell v-for="column in columns" :key="column.key" :class="column.class"><slot :name="`cell-${column.key}`" :row="row" /></TableCell>
          </TableRow>
        </template>
      </TableBody>
    </Table>
    <EmptyState v-else class="m-4" :icon="emptyIcon" :title="empty" :description="emptyHelp"><slot name="empty" /></EmptyState>
  </Card>
</template>
