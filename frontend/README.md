# The Authority console

The administration console and account pages of Authority, served at `/ui/`: Nuxt 4 built to static files, on top of the
API at `/api/v1`.

```bash
pnpm install
NUXT_PUBLIC_MOCK_MODE=true pnpm dev   # made-up data, no server; ?role=viewer shows another role
pnpm dev                              # against a server at http://localhost:4000 (AUTHORITY_DEV_SERVER)
pnpm deploy:local                     # builds it into ../public/ui, where the server serves it
pnpm typecheck && pnpm test           # types and unit tests
pnpm test:e2e                         # a browser, on a build with made-up data: every page in both themes and on a phone, with axe
E2E_LIVE_URL=http://localhost:4000 E2E_EMAIL=... E2E_PASSWORD=... pnpm test:e2e   # the console on a real server
```

| Folder | What is in it |
| --- | --- |
| `types/api.ts` | The records of the API |
| `services/api` | `contract.ts` is all the console asks of a server; `liveDriver.ts` and `mockDriver.ts` implement it |
| `stores` | Who is signed in, and the state of the shell |
| `composables` | `useLoad` (read), `useList` (filters in the address, pages), `useAction` (one change at a time) |
| `components/ui` | The design system's controls; `components/common` the patterns made of them |

The server decides what each role may do. The console only leaves out what would be refused.

## Rules

- A new call goes into the contract and both drivers. The mock driver refuses what the server refuses.
- Colours are tokens of `assets/css/main.css`; `tests/design-guardrails.test.ts` refuses others, shadows and gradients.
- No inline scripts or styles: the server's content policy allows the build's own scripts by their hashes.

## Origin

The design tokens, the controls in `components/ui`, the shell and the API driver pattern come from
[JoobQUI](https://github.com/azutoolkit/joobqui), under the MIT licence: Copyright (c) 2026 JoobQ LLC. The licence text
is in `LICENSE-JOOBQUI`.
