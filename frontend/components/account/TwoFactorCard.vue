<script setup lang="ts">
import { Copy, Download, ShieldCheck } from 'lucide-vue-next'
import type { Enrolment } from '~/types/api'
import { encodeQr, qrPath } from '~/utils/qr'

const session = useSessionStore()
const api = useApi()
const copy = useCopy()
const me = computed(() => session.me!)
const on = computed(() => me.value.user.two_factor)

/** Which change asks for the password now. */
const asking = ref<'start' | 'renew' | 'disable' | null>(null)
const ASKS = {
  start: { title: 'Set up two-factor authentication', description: 'You get a secret for an authenticator app on your phone.', action: 'Go on', work: async (password: string) => (enrolment.value = await api.me.startTwoFactor(password)) },
  renew: { title: 'Make new recovery codes?', description: 'The old ones stop working.', action: 'Make new codes', work: async (password: string) => (codes.value = await api.me.renewRecoveryCodes(password)) },
  disable: { title: 'Turn two-factor authentication off?', description: 'Your password alone then signs you in, and your recovery codes stop working.', action: 'Turn it off', work: async (password: string) => (await api.me.disableTwoFactor(password), session.load()) },
}
const ask = computed(() => ASKS[asking.value ?? 'start'])

const enrolment = ref<Enrolment | null>(null)
const qr = computed(() => {
  const matrix = enrolment.value && encodeQr(enrolment.value.uri)
  return matrix ? qrPath(matrix) : null
})
const code = ref('')
const { busy, errors, failure, run } = useAction({ inline: true })
async function confirm() {
  if (await run(async () => (codes.value = await api.me.confirmTwoFactor(code.value.replace(/\s/g, ''))), { failed: 'That code is not right', fields: ['code'] })) {
    enrolment.value = null
    code.value = ''
  }
}

// Shown once. The account is read again only when they are saved, so that nothing takes the dialog away before.
const codes = ref<string[] | null>(null)
async function saved() {
  codes.value = null
  await session.load()
}
function download() {
  const text = `Recovery codes for ${me.value.user.email} at ${me.value.server.issuer}\nEach works once.\n\n${(codes.value ?? []).join('\n')}\n`
  const link = document.createElement('a')
  link.href = URL.createObjectURL(new Blob([text], { type: 'text/plain' }))
  link.download = 'authority-recovery-codes.txt'
  link.click()
  URL.revokeObjectURL(link.href)
}
</script>

<template>
  <Card>
    <CardHeader>
      <CardTitle class="flex flex-wrap items-center gap-2"><ShieldCheck class="size-4" aria-hidden="true" /> Two-factor authentication <Badge :variant="on ? 'success' : 'muted'">{{ on ? 'on' : 'off' }}</Badge></CardTitle>
      <CardDescription>A code from an app on your phone, asked for after your password.</CardDescription>
    </CardHeader>
    <CardContent class="space-y-4">
      <template v-if="on">
        <p class="text-sm">You have <strong>{{ plural(me.recovery_codes_left, 'recovery code') }}</strong> left. Each signs you in once without your phone.</p>
        <div class="flex flex-wrap gap-2">
          <Button variant="outline" @click="asking = 'renew'">New recovery codes</Button>
          <Button variant="outline" :disabled="me.two_factor_required" @click="asking = 'disable'">Turn off</Button>
        </div>
        <p v-if="me.two_factor_required" class="text-xs text-muted-foreground">This server asks a second factor of everyone who uses the console, so yours stays on.</p>
      </template>
      <Button v-else-if="!enrolment" @click="asking = 'start'">Set it up</Button>
      <div v-else class="grid gap-6 sm:grid-cols-[auto_minmax(0,1fr)]">
        <figure v-if="qr" class="space-y-1.5">
          <svg :viewBox="`0 0 ${qr.size} ${qr.size}`" class="size-48 rounded-lg border bg-white" role="img" aria-label="QR code for your authenticator app" shape-rendering="crispEdges"><path :d="qr.path" fill="#000" /></svg>
          <figcaption class="text-xs text-muted-foreground">Scan it with your authenticator app.</figcaption>
        </figure>
        <div class="space-y-4">
          <div class="space-y-1.5"><p class="text-sm font-medium">Or type this key into the app</p><div class="rounded-md border bg-muted px-3 py-1" data-testid="two-factor-secret"><CopyValue :value="enrolment.secret" what="Key" /></div></div>
          <form class="max-w-xs space-y-3" novalidate @submit.prevent="confirm">
            <FormField id="two-factor-code" v-slot="{ field }" label="The code it shows" :error="errors.code"><Input v-bind="field" v-model="code" inputmode="numeric" autocomplete="one-time-code" placeholder="123456" /></FormField>
            <p v-if="failure" class="text-sm text-danger" role="alert">{{ failure }}</p>
            <div class="flex gap-2"><Button type="submit" :disabled="busy || !code.trim()">Turn it on</Button><Button type="button" variant="ghost" @click="enrolment = null">Cancel</Button></div>
          </form>
        </div>
      </div>
    </CardContent>
  </Card>

  <PasswordPrompt :open="asking !== null" :title="ask.title" :description="ask.description" :action="ask.action" :work="ask.work" :destructive="asking === 'disable'" @update:open="(open) => !open && (asking = null)" />

  <Dialog :open="codes !== null" @update:open="(open) => !open && saved()">
    <DialogContent @interact-outside.prevent>
      <DialogHeader><DialogTitle>Save your recovery codes</DialogTitle><DialogDescription>When you lose your phone, each of these signs you in once. This is the only time they are shown.</DialogDescription></DialogHeader>
      <ul class="grid grid-cols-2 gap-1.5 rounded-lg border bg-muted p-3 font-mono text-sm" data-testid="recovery-codes"><li v-for="entry in codes" :key="entry">{{ entry }}</li></ul>
      <DialogFooter>
        <Button variant="outline" @click="copy((codes ?? []).join('\n'), 'Recovery codes')"><Copy /> Copy</Button>
        <Button variant="outline" @click="download"><Download /> Download</Button>
        <Button @click="saved">I have saved them</Button>
      </DialogFooter>
    </DialogContent>
  </Dialog>
</template>
