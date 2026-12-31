---
description: The reasons behind the rules you run into.
---

# What protects it

Whoever controls the sign-in controls every application behind it. These are the choices that follow.

## Only the modern grants

With the password grant an application sees the password. With the implicit grant a token travels in an address, where histories and logs keep it. Neither is needed any more, so neither exists. PKCE is required of every application, also of those with a secret: it costs nothing and makes a stolen code worthless.

## Addresses must match exactly

A code sent to the wrong address is a stolen account. So a redirect address is compared as a whole, without wildcards, and must be `https`. The exception is the person's own machine, where a program listens on whatever port is free.

## Short access tokens, refresh tokens that work once

An API that checks tokens by itself cannot know that one was revoked. Fifteen minutes is how long you accept that for. Refresh tokens change with every use: when a thief and the application both use the same one, the second use shows that there are two, and Authority refuses both from then on.

## Secrets that cannot be read back

Passwords are kept with bcrypt. Session tokens, application secrets, agent tokens, recovery codes and mailed links are random, and only their SHA-256 is kept: a copy of the database opens nothing. What must be read back, such as signing keys and authenticator secrets, is encrypted with `AUTHORITY_SECRETS_KEY`, which is not in the database. A stolen backup alone is not enough.

## Sign-in says as little as it can

A wrong password, an unknown address and a locked account get the same answer, in the same time. A password reset says the same whether or not there is an account. Somebody who tries addresses learns nothing about who is here.

A lock ends by itself, because a lock that lasts would let anybody shut people out.

## Never joined by email

When somebody signs in with Google under an address that an account here has, it is tempting to join the two. But then whoever gets that address at any provider you allow gets the account. People connect a provider themselves, while they are signed in.

## Asking again

A browser left open is enough to read, but not to change what protects the account. For a new address, password, second factor or agent token, Authority asks for the password once more, or for a fresh sign-in from people who have none.

## Agents ask, people decide

An agent reads text that others wrote, and text can hold instructions. So no rule here depends on the agent's judgement:

- it never has more than its person, and never a super admin's powers;
- a change waits for a person, who sees which tool and which values;
- roles, secrets, keys, settings and deletion are not tools at all;
- the record names the agent and the person.

When a change is allowed, the worker checks again that the agent's token and its person still stand. Between asking and deciding a lot can happen.

## Two people for a look at production

The dashboard of a running application shows a lot, so one person's account must not be enough to open it. The one who asks and the one who approves are always two, and the database refuses a row that says otherwise.

A device code can be used to trick people: somebody starts a sign-in on their own machine and sends you the code. So the page names the deployment and tells you to compare the code, the request says who typed it, and an approver reads both before anything opens. The token is bound to a key that never leaves the command line, and is good for one deployment only.

The deployment asks Authority every 15 seconds whether the token still counts. When Authority cannot be reached, the dashboard closes. That is the safe way round: nobody needs it to serve customers.

## What is left to you

- `AUTHORITY_SECRETS_KEY` and the database together are everything. Keep them apart.
- An API behind Authority must check `aud`, `token_type` and scopes itself. [How](../how-to/protect-an-api.md).
- Require a second factor for the console, and keep super admins to two or three people.
