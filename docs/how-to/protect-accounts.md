---
description: Second factors, locked and lost accounts, and people who leave.
---

# Protect accounts

## Ask for a second factor

People turn it on under **Your account**, **Security**, with any authenticator app. They get ten recovery codes, each good for one sign-in without the app.

To require it of everyone who uses the console, turn on **Second factor for the console** in the settings. Whoever has none can do nothing else until they set it up. Set up your own first.

## Somebody lost their phone

They sign in with a recovery code. Without one, an administrator makes sure who is asking, by some way other than mail, opens the account under **Users** and turns the second factor off.

## Somebody is locked out

Five wrong passwords in a row lock an account for 15 minutes. **Unlock** it on its page, or from a shell:

```bash
./authority accounts:unlock ada@example.com
```

A password reset from the sign-in page also works while an account is locked.

## No administrator can sign in

From a shell of the server:

```bash
./authority accounts:password ada@example.com
```

```bash
./authority accounts:role ada@example.com super_admin
```

## Somebody leaves

**Disable** the account. Their sessions end, and applications can no longer use their tokens. The audit log keeps their name. **Delete** removes the account and what belongs to it for good.

## An account was taken over

1. **Disable** it, which ends the thief's access.
2. Read what happened: open the audit log and filter by the account.
3. **Enable** it and mail the owner a link for a new password. A new password ends every token issued before it.
4. Check under the account which other providers it signs in with.
