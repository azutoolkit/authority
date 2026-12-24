---
description: The server, its worker, PostgreSQL and Redis on one machine.
---

# Run it with Docker Compose

`compose.yml` in the repository starts everything Authority needs. It suits a trial and a small installation on one machine.

| Service | What it is |
| --- | --- |
| `server` | The pages, the protocols, the API and the console, on `127.0.0.1:4000` |
| `worker` | Sends the mail, makes the changes agents were allowed, deletes what has expired |
| `postgres`, `redis` | The data, in the volumes `postgres` and `redis` |
| `mailbox` | Catches mail instead of sending it, at `http://localhost:8025`. Only with `--profile mailbox` |

## Start

Write the secrets to `.env.compose`, which git ignores:

```bash
cat > .env.compose <<END
AUTHORITY_URL=https://auth.example.com
POSTGRES_PASSWORD=$(openssl rand -hex 16)
SESSION_SECRET=$(openssl rand -hex 32)
AUTHORITY_SECRETS_KEY=$(openssl rand -hex 32)
MAIL_URL=smtp://user:password@smtp.example.com:587
END
```

Any other variable of the [configuration](../reference/configuration.md) may stand there too. Then:

```bash
docker compose --env-file .env.compose up -d --build
```

```bash
docker compose --env-file .env.compose exec server ./authority accounts:create ada@example.com "Ada Lovelace"
```

The server applies its database migrations when it starts.

## Put a proxy in front

The server listens on this machine only, without a certificate. A proxy such as Caddy or nginx takes the `https` requests for `AUTHORITY_URL` and passes them to `127.0.0.1:4000`. Then tell Authority whose `X-Forwarded-For` to believe, or all visitors count as one address in the limits and the audit log:

```bash
docker network inspect authority_default --format '{{(index .IPAM.Config 0).Subnet}}'
```

Put the answer in `.env.compose` as `TRUSTED_PROXIES` and run the `up` command again.

## Update

```bash
git pull
```

```bash
docker compose --env-file .env.compose up -d --build
```

## Keep a copy

Back up the database and, somewhere else, `AUTHORITY_SECRETS_KEY`: without it the signing keys and authenticator secrets in the backup cannot be read.

```bash
docker compose --env-file .env.compose exec postgres pg_dump -U authority authority > authority.sql
```
