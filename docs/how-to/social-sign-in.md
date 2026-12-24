---
description: Let people sign in with an account they have elsewhere.
---

# Sign in with Google, GitHub and others

Authority knows Google, GitHub, Microsoft, Apple, Discord, LinkedIn and Facebook.

## Set a provider up

1. Register an application at the provider. As redirect address, give it

   ```
   https://auth.example.com/oauth/social/<name>/callback
   ```

   with `google`, `github`, `microsoft`, `apple`, `discord`, `linkedin` or `facebook` as the name.
2. In the console, open **Settings**, **Sign-in providers**, and **Set up** the provider with the client id and secret it gave you. For Microsoft, `Tenant` limits it to your organization.

The button is on the sign-in page at once. The secret is encrypted in the database and never shown again.

## Who may come in

By default, nobody gets an account this way. People who have one connect the provider under **Your account** and use it from then on.

To make an account on the first sign-in, turn on **Sign up with another provider** in the settings.

Authority never joins a provider to an existing account because the email addresses are the same: whoever controls that address elsewhere would get the account. Someone in that position signs in with their password and connects the provider themselves.
