<script setup lang="ts">
import { Lock } from 'lucide-vue-next'
import type { Setting } from '~/types/api'

/** One setting, saved on its own. */
const props = defineProps<{ setting: Setting; readonly: boolean }>()
const emit = defineEmits<{ saved: [setting: Setting] }>()
const api = useApi()
const { busy, errors, failure, run, clear } = useAction({ inline: true })
const id = computed(() => `setting-${props.setting.name}`)
const value = ref(props.setting.value)
watch(() => props.setting.value, (now) => (value.value = now))
const fixed = computed(() => props.readonly || props.setting.locked)
const shownDefault = computed(() => (props.setting.kind === 'flag' ? (props.setting.default === 'true' ? 'on' : 'off') : props.setting.default))

async function send(work: () => Promise<Setting>) {
  let saved: Setting | null = null
  const done = await run(async () => (saved = await work()), { failed: 'Could not save', done: `${props.setting.label}: saved`, fields: ['value'] })
  if (done && saved) emit('saved', saved)
  else if (props.setting.kind === 'flag') value.value = props.setting.value
}
const save = () => send(() => api.settings.change(props.setting.name, String(value.value)))
function flip(on: boolean) {
  value.value = String(on)
  void save()
}
</script>

<template>
  <div class="grid gap-3 border-b py-5 first:pt-0 last:border-b-0 last:pb-0 md:grid-cols-[minmax(0,3fr)_minmax(0,2fr)] md:gap-8">
    <div class="space-y-1">
      <div class="flex flex-wrap items-center gap-2"><Label :for="id">{{ setting.label }}</Label><Badge v-if="setting.locked" variant="warning"><Lock aria-hidden="true" /> set by {{ setting.variable }}</Badge></div>
      <p :id="`${id}-help`" class="text-xs text-muted-foreground">{{ setting.help }}</p>
    </div>
    <div class="space-y-1.5">
      <div v-if="setting.kind === 'flag'" class="flex items-center gap-3">
        <Switch :id="id" :model-value="value === 'true'" :disabled="fixed || busy" :aria-describedby="`${id}-help`" @update:model-value="flip" />
        <span class="text-sm text-muted-foreground">{{ value === 'true' ? 'On' : 'Off' }}</span>
      </div>
      <form v-else class="flex items-center gap-2" novalidate @submit.prevent="save">
        <Input :id="id" v-model="value" type="number" class="w-28" :min="setting.minimum ?? undefined" :max="setting.maximum ?? undefined" :disabled="fixed" :aria-describedby="`${id}-help`" :aria-invalid="!!errors.value || undefined" @input="clear" />
        <Button v-if="String(value) !== setting.value" type="submit" size="sm" :disabled="busy">Save</Button>
      </form>
      <p v-if="errors.value || failure" class="text-xs text-danger" role="alert">{{ errors.value ? `It ${errors.value}` : failure }}</p>
      <p class="flex flex-wrap items-center gap-2 text-xs text-muted-foreground">
        Default: {{ shownDefault }}
        <Button v-if="!fixed && setting.value !== setting.default" variant="link" size="sm" class="h-auto p-0 text-xs" :aria-label="`Use the default for ${setting.label}`" :disabled="busy" @click="send(() => api.settings.reset(setting.name))">Use it</Button>
      </p>
    </div>
  </div>
</template>
