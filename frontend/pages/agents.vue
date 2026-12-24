<script setup lang="ts">
useHead({ title: 'Agents' })
const session = useSessionStore()
const TABS = [{ id: 'requests', label: 'Requests' }, { id: 'tokens', label: 'Tokens' }] as const
const tab = useTab(() => TABS.map(({ id }) => id))
</script>

<template>
  <PageHeader title="Agents" description="Programs that work on this server for a person, through MCP." />
  <ClosedPage v-if="!session.isViewer" />
  <TabNav v-else v-model="tab" :tabs="[...TABS]" label="Agents">
    <template #requests><RequestList /></template>
    <template #tokens><TokenList /></template>
  </TabNav>
</template>
