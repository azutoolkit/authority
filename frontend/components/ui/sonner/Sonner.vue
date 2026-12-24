<script setup lang="ts">
import { Toaster } from 'vue-sonner'
import 'vue-sonner/style.css'

const colorMode = useColorMode()
</script>

<template>
  <Toaster
    position="bottom-right"
    :theme="colorMode.value === 'light' ? 'light' : 'dark'"
    :toast-options="{ class: 'font-sans' }"
    close-button
    rich-colors
  />
</template>
