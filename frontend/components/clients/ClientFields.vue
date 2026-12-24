<script setup lang="ts">
import type { ClientForm } from '~/utils/clients'

/** The fields of an application, for registering one and for changing it. */
const form = defineModel<ClientForm>({ required: true })
defineProps<{ errors: Record<string, string>; disabled?: boolean }>()
const api = useApi()
const { data: grants } = useLoad(() => api.clients.grantTypes())
const { data: scopes } = useLoad(() => api.scopes.list())

// Out of the template: the type checker reads `//` in an attribute as a comment
const EXAMPLES = { site: 'https://', redirect: 'https://app.example.com/callback', logout: 'https://app.example.com/' }
const redirects = computed(() => form.value.grant_types.includes('authorization_code'))
const toggle = (list: 'grant_types' | 'scopes', name: string, on: boolean) => {
  form.value[list] = on ? [...form.value[list], name] : form.value[list].filter((entry) => entry !== name)
}
</script>

<template>
  <fieldset :disabled="disabled" class="space-y-6">
    <div class="grid gap-4 sm:grid-cols-2">
      <FormField id="client-name" v-slot="{ field }" label="Name" help="People see it when they are asked to allow it." :error="errors.name"><Input v-bind="field" v-model="form.name" autocomplete="off" required /></FormField>
      <FormField id="client-description" v-slot="{ field }" label="Description" :error="errors.description"><Input v-bind="field" v-model="form.description" autocomplete="off" /></FormField>
      <FormField id="client-homepage" v-slot="{ field }" label="Homepage" :error="errors.homepage_uri"><Input v-bind="field" v-model="form.homepage_uri" type="url" :placeholder="EXAMPLES.site" autocomplete="off" /></FormField>
      <FormField id="client-logo" v-slot="{ field }" label="Logo address" :error="errors.logo_uri"><Input v-bind="field" v-model="form.logo_uri" type="url" :placeholder="EXAMPLES.site" autocomplete="off" /></FormField>
    </div>

    <fieldset class="space-y-2">
      <legend class="text-sm font-medium">What it may do</legend>
      <div class="grid gap-2 sm:grid-cols-2">
        <label v-for="grant in grants ?? []" :key="grant.name" class="flex items-start gap-3 rounded-lg border p-3 has-[:disabled]:opacity-50">
          <Checkbox class="mt-0.5" :model-value="form.grant_types.includes(grant.name)" :disabled="grant.needs_secret && !form.confidential" :aria-label="grantLabel(grant.name)" @update:model-value="(on) => toggle('grant_types', grant.name, on === true)" />
          <span class="min-w-0"><span class="block text-sm font-medium">{{ grantLabel(grant.name) }}</span><span class="block text-xs text-muted-foreground">{{ grant.description }}{{ grant.needs_secret ? '; needs a secret' : '' }}</span></span>
        </label>
      </div>
      <p v-if="errors.grant_types" class="text-xs text-danger" role="alert">These {{ errors.grant_types }}</p>
    </fieldset>

    <div v-if="redirects" class="grid gap-4 sm:grid-cols-2">
      <FormField id="client-redirects" v-slot="{ field }" label="Redirect addresses" help="Where people come back after signing in, one on each line. They must match exactly." :error="errors.redirect_uris"><Textarea v-bind="field" v-model="form.redirect_uris" class="font-mono text-xs" spellcheck="false" :placeholder="EXAMPLES.redirect" /></FormField>
      <FormField id="client-logouts" v-slot="{ field }" label="Addresses after signing out" help="Optional, one on each line." :error="errors.post_logout_redirect_uris"><Textarea v-bind="field" v-model="form.post_logout_redirect_uris" class="font-mono text-xs" spellcheck="false" :placeholder="EXAMPLES.logout" /></FormField>
    </div>

    <fieldset class="space-y-2">
      <legend class="text-sm font-medium">Scopes it may ask for</legend>
      <div class="grid gap-x-4 gap-y-2 sm:grid-cols-2">
        <label v-for="scope in scopes ?? []" :key="scope.name" class="flex items-start gap-3 py-1">
          <Checkbox class="mt-0.5" :model-value="form.scopes.includes(scope.name)" :aria-label="scope.name" @update:model-value="(on) => toggle('scopes', scope.name, on === true)" />
          <span class="min-w-0"><span class="block font-mono text-xs">{{ scope.name }}</span><span class="block text-xs text-muted-foreground">{{ scope.description }}</span></span>
        </label>
      </div>
      <p v-if="errors.scopes" class="text-xs text-danger" role="alert">These {{ errors.scopes }}</p>
    </fieldset>
  </fieldset>
</template>
