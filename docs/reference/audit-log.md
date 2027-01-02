---
description: What is recorded, and how to read and keep it.
---

# Audit log

Every sign-in and every change is recorded, with who did it, from which address, to what, and how it ended. Passwords, tokens, codes and keys are never in it.

## Outcomes

| Outcome | |
| --- | --- |
| `ok` | It happened |
| `refused` | It was not allowed, or the password or code was wrong |
| `failed` | Something broke |
| `pending` | The server stopped in the middle. Check whether it happened. A `dashboard.change` always stays so: its `dashboard.change_result` says how it ended |

A change of who has access is written as `pending` before it is made. If the log cannot be written, the change does not happen. In the same way nobody gets into the dashboard for production without a record of it.

## Actions

| Start | Actions |
| --- | --- |
| `session.` | `sign_in`, `sign_out`, `revoke`, `revoke_all` |
| `user.` | `create`, `update`, `role`, `password`, `password_link`, `forgot_password`, `verify_email`, `unlock`, `disable`, `enable`, `delete` |
| `mfa.` | `enable`, `disable`, `verify` (a wrong code), `recovery_codes`, `recovery_code_used` |
| `identity.` | `connect`, `disconnect` |
| `consent.` | `grant`, `revoke` |
| `client.` | `create`, `update`, `secret`, `disable`, `enable`, `delete` |
| `scope.` | `create`, `update`, `delete` |
| `agent_token.` | `create`, `revoke` |
| `agent_request.` | `allow`, `decline` |
| `setting.` | `change`, `reset` |
| `provider.` | `save`, `delete` |
| `signing_key.` | `rotate` |
| `audit.` | `export` |
| `dashboard.` | `open`, `close`: a visit to the [dashboard for production](../how-to/look-at-production.md); `change`, `change_result`: a change signed there, and how it went |

What an agent did names both the agent and the person it acted for.

## Read and keep it

![The audit log](../images/audit.png)

The console filters by action, outcome, person and time, and the address of the page holds the filter, so you can send it to a colleague. An administrator downloads what is shown as CSV or JSON.

Authority never deletes from the log. To limit how long you keep it, delete old rows of the table `audit_events` in PostgreSQL.
