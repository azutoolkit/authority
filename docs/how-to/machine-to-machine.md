---
description: A nightly job or a service that acts for itself.
---

# Call an API without a person

1. Add a scope for what the job may do, such as `reports:read`, under **Scopes**.
2. Register the application with the kind **Machine to machine** and give it that scope. Keep the secret where the job reads its other secrets.
3. Ask for a token:

```bash
curl https://auth.example.com/oauth/token -u "$CLIENT_ID:$CLIENT_SECRET" \
  -d grant_type=client_credentials -d scope=reports:read
```

```json
{"access_token": "eyJ…", "token_type": "Bearer", "scope": "reports:read", "expires_in": 900, …}
```

4. Send it to your API as `Authorization: Bearer <token>`.

There is no refresh token: ask for a new access token when this one is about to expire. Do not ask for one with every call.

In such a token `sub` is the client id and `gty` is `client_credentials`. An API that also serves people tells them apart by it.
