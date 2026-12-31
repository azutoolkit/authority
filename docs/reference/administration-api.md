---
description: The JSON API behind the console.
---

# Administration API

Everything the console does goes through `/api/v1`. `GET /api/v1/openapi.json` describes every request and answer (OpenAPI 3.1), for a signed-in viewer.

## Calling it

It is called with the browser's session: whoever is signed in at Authority may call what their [role](roles.md) allows. There is no key for programs. A program that works for a person is an [agent](../how-to/connect-an-agent.md); a program that needs accounts made from a shell uses the [command line](command-line.md).

Every change needs the header `X-Requested-With: authority`, which another website cannot make a browser send.

## Lists

A list answers `{"items": […], "next_cursor": …}`, newest first. Pass `next_cursor` as `cursor` for the next page, and `limit` for up to 200 entries.

## Errors

```json
{"error": {"code": "unauthorized", "message": "Sign in first", "details": null, "request_id": "req_…"}}
```

| Status | When |
| --- | --- |
| 401 | Nobody is signed in |
| 403 | The role does not allow it, a password typed to confirm is wrong (`password_required`), or a second factor has to be set up first (`two_factor_required`) |
| 404 | There is no such thing |
| 409 | It does not fit what is there now, such as deleting a scope that is in use |
| 422 | A value is wrong. `details` names the fields |
| 429 | Too often. `Retry-After` says when to come back |

## Routes

The role is the lowest that may call the route. Nobody manages an account above their own role.

### Your own account

| Route | Does | Role |
| --- | --- | --- |
| `GET /me` | Who is signed in | user |
| `PATCH /me` | Change your name | user |
| `PUT /me/email` | Change your address | user |
| `PUT /me/password` | Change your password | user |
| `GET /me/sessions` | List where you are signed in | user |
| `DELETE /me/sessions` | Sign out everywhere else | user |
| `DELETE /me/sessions/:id` | Sign out somewhere | user |
| `GET /me/consents` | List the applications you allowed | user |
| `DELETE /me/consents/:id` | Take a permission back | user |
| `GET /me/identities` | List the other providers you sign in with | user |
| `POST /me/identities/:id/disconnect` | Stop signing in with another provider | user |
| `POST /me/two-factor` | Get a secret for an authenticator app | user |
| `POST /me/two-factor/confirm` | Turn two-factor authentication on | user |
| `POST /me/two-factor/recovery-codes` | Make new recovery codes | user |
| `POST /me/two-factor/disable` | Turn two-factor authentication off | user |

### Overview

| Route | Does | Role |
| --- | --- | --- |
| `GET /overview` | Count accounts, applications and sign-ins | viewer |
| `GET /openapi.json` | Describe this API | viewer |

### Accounts

| Route | Does | Role |
| --- | --- | --- |
| `GET /users` | List the accounts | viewer |
| `POST /users` | Make an account and mail an invitation | admin |
| `GET /users/:id` | Show an account | viewer |
| `PATCH /users/:id` | Change the name or address of an account | admin |
| `DELETE /users/:id` | Delete an account | admin |
| `PUT /users/:id/role` | Give an account another role | admin |
| `POST /users/:id/disable` | Disable an account and end its sessions | admin |
| `POST /users/:id/enable` | Enable an account | admin |
| `POST /users/:id/unlock` | Unlock an account | admin |
| `POST /users/:id/password-link` | Mail a link to set a new password | admin |
| `DELETE /users/:id/two-factor` | Turn off the second factor of an account | admin |
| `DELETE /users/:id/sessions` | End the sessions of an account | admin |
| `GET /users/:id/identities` | List the other providers an account signs in with | viewer |

### Applications

| Route | Does | Role |
| --- | --- | --- |
| `GET /clients` | List the applications | viewer |
| `POST /clients` | Register an application | admin |
| `GET /clients/:id` | Show an application | viewer |
| `PUT /clients/:id` | Change an application | admin |
| `DELETE /clients/:id` | Delete an application | admin |
| `POST /clients/:id/secret` | Give an application a new secret | admin |
| `POST /clients/:id/disable` | Disable an application | admin |
| `POST /clients/:id/enable` | Enable an application | admin |
| `GET /grant-types` | List what an application may be registered for | viewer |

### Scopes

| Route | Does | Role |
| --- | --- | --- |
| `GET /scopes` | List the scopes | viewer |
| `POST /scopes` | Add a scope | admin |
| `PATCH /scopes/:id` | Change the description of a scope | admin |
| `DELETE /scopes/:id` | Delete a scope | admin |

### Sessions and permissions

| Route | Does | Role |
| --- | --- | --- |
| `GET /sessions` | List who is signed in | viewer |
| `DELETE /sessions/:id` | End a session | admin |
| `GET /consents` | List what people allowed applications | viewer |
| `DELETE /consents/:id` | Take a permission back for someone | admin |

### Audit log

| Route | Does | Role |
| --- | --- | --- |
| `GET /audit-events` | Read the audit log | viewer |
| `GET /audit-events/export` | Download the audit log | admin |

### Agents

| Route | Does | Role |
| --- | --- | --- |
| `POST /me/agent-tokens` | Make a token for an agent of yours | viewer |
| `DELETE /me/agent-tokens/:id` | Revoke a token of yours | viewer |
| `GET /agent-tokens` | List the tokens of everyone's agents | viewer |
| `DELETE /agent-tokens/:id` | Revoke the token of someone's agent | admin |
| `GET /agent-requests` | List the changes agents asked for | viewer |
| `POST /agent-requests/:id/allow` | Allow a change an agent asked for | admin |
| `POST /agent-requests/:id/decline` | Decline a change an agent asked for | admin |

### Looks at production

What a person may do here is up to the deployment, not to their role. [How it works](../how-to/production-access.md).

| Route | Does | Role |
| --- | --- | --- |
| `GET /dashboard-requests` | List who asked to look at the dashboard of a deployment: your own, those you approve, all of them for viewers | user |
| `POST /dashboard-requests/:id/approve` | Let someone look at a dashboard | user |
| `POST /dashboard-requests/:id/refuse` | Refuse to let someone look at a dashboard | user |
| `POST /dashboard-requests/:id/revoke` | End someone's look at a dashboard | user |
| `GET /dashboard-targets` | List the deployments whose dashboard may be looked at | viewer |
| `POST /dashboard-targets` | Add a deployment | super_admin |
| `PUT /dashboard-targets/:id` | Change a deployment | super_admin |
| `DELETE /dashboard-targets/:id` | Delete a deployment | super_admin |
| `PUT /dashboard-targets/:id/members` | Say who may ask and who approves | super_admin |

### Settings, providers and keys

| Route | Does | Role |
| --- | --- | --- |
| `GET /settings` | List the settings | viewer |
| `PUT /settings/:name` | Change a setting | admin |
| `DELETE /settings/:name` | Put a setting back to its default | admin |
| `GET /identity-providers` | List the providers people may sign in with | viewer |
| `PUT /identity-providers/:name` | Set a provider up | admin |
| `DELETE /identity-providers/:name` | Remove a provider | admin |
| `GET /signing-keys` | List the keys that sign tokens | viewer |
| `POST /signing-keys` | Make a new signing key | super admin |
