---
description: Sign people in from an application that cannot keep a secret.
---

# Sign in from a browser or mobile app

An application on a person's own device has no secret: anybody could read it there. It proves with PKCE that the one who trades the code is the one who asked for it.

## Register it

In **Applications**, choose the kind **Browser or mobile app**. Its redirect addresses may be:

| Address | For |
| --- | --- |
| `https://app.example.com/callback` | A website, or a mobile app that claims the link |
| `http://127.0.0.1/callback` | A program on a computer. It may listen on any port |
| `com.example.app:/callback` | A mobile app with a scheme of its own. The scheme needs a dot |

## Sign in

Use a library for your platform (`oidc-client-ts`, AppAuth) and give it the issuer, the client id, the redirect address and `openid profile email` as scope. It does this:

1. Makes a random `code_verifier` and `state`, and keeps both.
2. Opens the browser at `/oauth/authorize` with `response_type=code`, `client_id`, `redirect_uri`, `scope`, `state`, `code_challenge` and `code_challenge_method=S256`.
3. Checks that `state` comes back unchanged, and trades the code:

```bash
curl https://auth.example.com/oauth/token \
  -d grant_type=authorization_code -d client_id=$CLIENT_ID \
  -d code=$CODE -d redirect_uri=https://app.example.com/callback -d code_verifier=$VERIFIER
```

Any website may call the endpoints for applications from a browser (CORS). They never read a cookie.

## Stay signed in

The access token works for 15 minutes. Renew it with the refresh token:

```bash
curl https://auth.example.com/oauth/token \
  -d grant_type=refresh_token -d client_id=$CLIENT_ID -d refresh_token=$REFRESH_TOKEN
```

The answer has a **new** refresh token. Store it and forget the old one: when an old one is used again, somebody has a copy, and Authority refuses every refresh token of that sign-in from then on. The answer is `invalid_grant`: send the person to sign in again. Renew from one place at a time, or two tabs of one website will do this to each other.

## Bind tokens to the device

A stolen token is worthless to a thief when it is bound to a key that never leaves the device. Send a `DPoP` header with a proof ([RFC 9449](https://www.rfc-editor.org/rfc/rfc9449)) to `/oauth/token`; the tokens then only work with a proof of the same key.
