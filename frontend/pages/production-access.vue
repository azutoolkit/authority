<script setup lang="ts">
useHead({ title: 'Production access' })
const session = useSessionStore()
const TABS = [{ id: 'requests', label: 'Requests' }, { id: 'deployments', label: 'Deployments' }] as const
const tab = useTab(() => TABS.map(({ id }) => id))
</script>

<template>
  <PageHeader title="Production access" description="People who look at the dashboard of a running deployment. Somebody else lets them in, for a while." />
  <LookList v-if="!session.isViewer" />
  <TabNav v-else v-model="tab" :tabs="[...TABS]" label="Production access">
    <template #requests><LookList /></template>
    <template #deployments><DeploymentList /></template>
  </TabNav>
</template>
