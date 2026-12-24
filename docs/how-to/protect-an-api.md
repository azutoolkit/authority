---
description: Check access tokens in your own API.
---

# Protect your API

Your API gets a token as `Authorization: Bearer <token>`. There are two ways to check it.

| | Check it yourself | Ask Authority |
| --- | --- | --- |
| How | Verify the signature with the published keys | `POST /oauth/introspect` |
| Cost | No request | A request for each check |
| A revoked token | Is accepted until it expires, 15 minutes at most | Is refused at once |

## Check it yourself

Use a JWT library that reads keys from an address, and check all of these:

- the signature, `RS256`, with a key from `https://auth.example.com/.well-known/jwks.json`;
- `iss` is `https://auth.example.com`;
- `aud` is `https://auth.example.com` too. Authority issues tokens for all your APIs together: tell them apart by scope;
- `exp` has not passed;
- `token_type` is `access_token`. Refresh tokens are signed with the same keys;
- `scope`, a list separated by spaces, holds what the call needs.

```javascript
import { createRemoteJWKSet, jwtVerify } from 'jose'

const issuer = 'https://auth.example.com'
const keys = createRemoteJWKSet(new URL(`${issuer}/.well-known/jwks.json`))

export async function check(token, scope) {
  const { payload } = await jwtVerify(token, keys, { issuer, audience: issuer, algorithms: ['RS256'] })
  if (payload.token_type !== 'access_token') throw new Error('not an access token')
  if (!payload.scope.split(' ').includes(scope)) throw new Error(`needs ${scope}`)
  return payload.sub
}
```

Let the library keep the keys, and fetch them again when a token names one it does not know: they [change](change-secrets-and-keys.md).

A token with a `cnf` claim is bound to a key. Accept it only with a DPoP proof of that key, or not at all.

## Ask Authority

Register your API as an application with a secret (**Machine to machine**), then:

```bash
curl https://auth.example.com/oauth/introspect -u "$CLIENT_ID:$CLIENT_SECRET" -d token=$TOKEN
```

```json
{"active": true, "scope": "reports:read", "cid": "01MAM…", "exp": 1798145788, "sub": "01MAM…", "aud": "https://auth.example.com"}
```

A token that expired, was revoked, or whose person was disabled, answers `{"active": false}` and nothing else.

## Decide what a token may do

A scope says what the *application* may do for the person. What the *person* may do is your API's to decide, from `sub`. Check both.
