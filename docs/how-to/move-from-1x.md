---
description: What changes for the applications that used Authority 1.x.
---

# Move an application from Authority 1.x

Authority 2 is a new server under the same name. It starts with an empty database: accounts, applications and permissions of 1.x do not come along, and nobody's tokens or password keep working.

{% hint style="warning" %}
The `.env` files committed to the repository of 1.x held secrets. Whoever used one of those values must change it wherever else it is used.
{% endhint %}

## Move the people

1. Set up a [server of version 2](run-in-production.md) beside the old one, at its own address or at the old one on the day you switch.
2. Invite people from **Users**. Each gets a mail with which they choose a password. The [administration API](../reference/administration-api.md) does the same for many.
3. People get a new `sub`. Match them to the records in your application by email address once, when `email_verified` is `true`, and store the new `sub`.

## Move an application

Register it again under **Applications**: it gets a new client id and secret. Then change these in its configuration. An application that reads `/.well-known/openid-configuration` finds the addresses by itself.

| 1.x | 2.0 |
| --- | --- |
| `/authorize` | `/oauth/authorize` |
| `/token` | `/oauth/token` |
| `/device/code`, `/device/token` | `/oauth/device/code`, and `/oauth/token` with the device grant |
| `/activate` | `/device` |
| Dashboard | `/ui/` |

And these in its code:

| 1.x | 2.0 |
| --- | --- |
| PKCE optional, `plain` accepted | PKCE required for every application, `S256` only |
| Password grant | Gone. Send the person to `/oauth/authorize` |
| Implicit grant | Gone. Use the authorization code with PKCE |
| Tokens signed with a shared secret | `RS256`, checked with the keys at `/.well-known/jwks.json` |
| One refresh token until it expires | A new refresh token with every renewal. Store it: using the old one again ends all of them |
| Redirect addresses matched loosely | They match exactly, and are `https` except on `localhost` |
| Anyone may register an application | An administrator registers it |

## Try it before you switch

- [ ] Someone new signs in and is asked for permission.
- [ ] The access token expires (15 minutes) and the application renews it, twice.
- [ ] Refusing the permission page ends in a friendly message, not an error.
- [ ] [Signing out](sign-out.md) leads back to the application.
