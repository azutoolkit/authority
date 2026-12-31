---
description: What tokens contain, how long they last and what ends them.
---

# Tokens and claims

All are JWTs signed with `RS256`. The header names the key (`kid`) in `/.well-known/jwks.json`.

## Access token

```json
{
  "iss": "https://auth.example.com",
  "aud": "https://auth.example.com",
  "sub": "01MAMWHDKHDDYH0G1EZBBSSZ8E",
  "cid": "01MAMWHMMEJ8T7VK37VP9JQRJ7",
  "scope": "openid profile email",
  "token_type": "access_token",
  "jti": "9c756448…",
  "iat": 1798144843,
  "exp": 1798145743
}
```

| Claim | |
| --- | --- |
| `sub` | The person. The application itself, when it acts for itself |
| `cid` | The application |
| `scope` | What was allowed, separated by spaces |
| `gty` | `client_credentials`, only when the application acts for itself |
| `act` | `{"sub": …}` with the application that acts for the person, after a [token exchange](../how-to/act-for-people.md) |
| `cnf` | `{"jkt": …}` with the key it is bound to, when it was asked for with DPoP |

A token for a [look at production](../how-to/production-access.md) has the deployment's address as `aud`, always a `cnf`, and ends with the approval. There is no refresh token beside it.

## ID token

`iss`, `sub`, `aud` (the client id), `iat`, `exp`, and `nonce` when one was sent. It says who signed in and nothing more: read the name and address at `/oauth/userinfo`.

## User information

| Claim | |
| --- | --- |
| `sub` | Never changes. Store this for a person |
| `name` | |
| `picture` | Only when there is one |
| `email`, `email_verified` | People go on to an application only with a verified address |
| `updated_at` | Seconds since 1970 |

## Lifetimes

| | Lasts | Setting |
| --- | --- | --- |
| Code | 1 minute, one use | |
| Access and ID token | 15 minutes | `access_token_minutes` |
| Refresh token | 14 days, one use | `refresh_token_idle_days` |
| Time without signing in, renewals included | 30 days | `refresh_token_days` |

## What ends them early

Authority's own endpoints refuse a token at once when

- it was revoked,
- the person was disabled or got a new password,
- the person or an administrator took the permission back,
- the application was disabled,
- the look at production it is for was ended.

An API that checks tokens by itself does not see this and accepts an access token until it expires. That is why they are short.

Using a refresh token a second time ends every refresh token of that sign-in.
