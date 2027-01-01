---
description: What the server needs, what to run and what to check before people depend on it.
---

# Run it in production

## What it needs

- PostgreSQL and Redis. Turn on Redis' append-only file: queued mail and changes that wait for a person are kept there.
- A mail server.
- An `https` address of its own, such as `https://auth.example.com`, without a path. It becomes the issuer of every token, so choose one you can keep.

## Build the image

```bash
docker build -t authority:2.0.0 .
```

The image runs as a user without privileges, listens on port 4000 and holds the console.

## Set the environment

With `CRYSTAL_ENV=production`, as in the image, the server refuses to start while one of these is missing:

| Variable | Value |
| --- | --- |
| `AUTHORITY_URL` | The `https` address people use |
| `DATABASE_URL` | `postgres://user:password@host:5432/authority` |
| `MAIL_URL` | `smtp://user:password@host:587` (STARTTLS) or `smtps://user:password@host` |
| `SESSION_SECRET` | `openssl rand -hex 32` |
| `AUTHORITY_SECRETS_KEY` | `openssl rand -hex 32`. **Keep a copy away from the database** |

Set these two as well:

| Variable | Value |
| --- | --- |
| `REDIS_URL` | `redis://host:6379/0` |
| `TRUSTED_PROXIES` | The address or range of your proxy, such as `10.0.0.0/8`. Without it every visitor counts as one address |

The rest is in the [configuration reference](../reference/configuration.md).

## Run two processes

Both use the same image and the same environment:

```bash
./authority
```

```bash
./authority worker
```

Without a worker no mail is sent, and changes that agents were allowed do not happen. The image's health check asks the server's port, so turn it off for the worker.

You may run several of each. They share PostgreSQL and Redis; the migrations run once, whoever starts first.

## Check it

| Address | Answers 200 when |
| --- | --- |
| `/health` | The process runs. For restarting it |
| `/ready` | PostgreSQL and Redis answer too. For sending traffic to it |

Then make the first account, which is a super admin:

```bash
./authority accounts:create ada@example.com "Ada Lovelace"
```

Before people depend on it:

- [ ] `https://auth.example.com/.well-known/openid-configuration` names your address as `issuer`.
- [ ] A password reset from the sign-in page arrives as mail.
- [ ] The audit log shows your own address, not your proxy's.
- [ ] Two people are super admins, each with a second factor.
- [ ] **Second factor for the console** is on, in the settings.
- [ ] A restored backup starts with your copy of `AUTHORITY_SECRETS_KEY`.

To see its requests, queries and errors while it runs, [look at production](look-at-production.md).

## Update

Start the new version of the server, then of the worker. Migrations are applied when the server starts. Take a backup first: a migration is not undone by starting the old version.
