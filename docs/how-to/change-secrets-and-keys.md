---
description: Replace a secret or a key without signing everybody out, or at once when it leaked.
---

# Change secrets and keys

## The secret of an application

Open the application and make a new secret. Choose how long the old one keeps working:

- **a day or a week** for a planned change: put the new secret into the application before it ends;
- **not at all** when it leaked.

## The keys that sign tokens

Tokens are signed with an RSA key from **Settings**, **Signing keys**. Only a super admin changes it.

- **Planned.** The new key is published at once and signs 15 minutes later, so that APIs that keep a copy of the keys know it in time. The old one stays published until no token signed with it can be valid.
- **It leaked.** Choose to stop the old keys at once. Every token signed before is worthless and people sign in again. APIs that keep a copy of the keys accept old tokens until they fetch the keys again.

## `SESSION_SECRET`

Put a new value into the environment and restart. Everybody signs in again. Nothing is lost.

## `AUTHORITY_SECRETS_KEY`

It encrypts the signing keys, authenticator secrets and provider secrets in the database. There is no tool to encrypt them anew: with another value the server cannot read them and does not start. If it leaked together with the database, treat all of them as known.

## The token of an agent

Revoke it under **Agents**, **Tokens**, and make a new one.
