<script setup lang="ts">
const colorMode = useColorMode()

// The theme changes at once, without every colour fading on its own.
watch(() => colorMode.value, () => {
  const html = document.documentElement
  html.classList.add('console-theme-changing')
  requestAnimationFrame(() => requestAnimationFrame(() => html.classList.remove('console-theme-changing')))
})
</script>

<template>
  <NuxtLayout>
    <NuxtPage />
  </NuxtLayout>
</template>
