---
description: End the session at Authority too, and bring people back.
---

# Sign people out

Ending the session in your application leaves people signed in at Authority: the next sign-in passes without a question. To end both:

1. Register where people come back to under **Addresses after signing out**.
2. End your own session.
3. Send the browser there:

```
https://auth.example.com/oauth/logout?id_token_hint=<ID token>&post_logout_redirect_uri=https://app.example.com/&state=<state>
```

With the ID token of the person who is signed in, they are signed out at once. It may have expired. Without one, or with somebody else's, Authority asks first, or any website could sign people out. Pass `client_id` in that case, so that it knows the application.

People go back only to an address that is registered. Otherwise they stay on Authority's sign-in page.

## Give the tokens back

Signing out ends the browser's session, not the tokens your application holds. Revoke the refresh token, so that nobody can renew them. Access tokens it gave out before work until they expire, 15 minutes at most; revoke those the same way when that is too long:

```bash
curl https://auth.example.com/oauth/revoke -u "$CLIENT_ID:$CLIENT_SECRET" -d token=$REFRESH_TOKEN
```
