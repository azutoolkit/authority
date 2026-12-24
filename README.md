<p align="center"><img src="public/assets/mark.svg" alt="" width="72"></p>

<h1 align="center">Authority</h1>

<p align="center">One sign-in for all your applications, on your own server.<br>
OAuth 2 and OpenID Connect, a console for administrators, and tools for AI agents that a person keeps in hand.</p>

<p align="center">
  <a href="https://github.com/azutoolkit/authority/actions/workflows/ci.yml"><img src="https://github.com/azutoolkit/authority/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT licence"></a>
</p>

![The console's overview](docs/images/overview.png)

- **Sign-in pages** that work without JavaScript: password, second factor, password reset, Google, GitHub and five more.
- **Modern OAuth only**: authorization code with PKCE, rotating refresh tokens, device codes, client credentials, token exchange, pushed requests, DPoP. No implicit or password grant.
- **A console** for accounts, applications, scopes, sessions, permissions, settings and signing keys, with an audit log of every change.
- **Tools for AI agents** over MCP. An agent sees what its person may see, and each change it asks for waits until a person allows it.

## Try it

You need Docker with Compose.

```bash
git clone https://github.com/azutoolkit/authority.git && cd authority
```

```bash
cat > .env.compose <<END
AUTHORITY_URL=http://localhost:4000
POSTGRES_PASSWORD=$(openssl rand -hex 16)
SESSION_SECRET=$(openssl rand -hex 32)
AUTHORITY_SECRETS_KEY=$(openssl rand -hex 32)
MAIL_URL=smtp://mailbox:1025?tls=none
END
```

```bash
docker compose --env-file .env.compose --profile mailbox up -d --build
```

```bash
docker compose --env-file .env.compose exec server ./authority accounts:create ada@example.com "Ada Lovelace"
```

Then open <http://localhost:4000/ui/>. The [tutorial](docs/tutorials/first-application.md) goes on from here to an application people sign in to.

## Documentation

| | |
| --- | --- |
| [Tutorial](docs/tutorials/first-application.md) | From an empty machine to a working sign-in |
| [How-to guides](docs/how-to/README.md) | Production, applications of each kind, protecting an API, agents |
| [Reference](docs/reference/README.md) | Endpoints, tokens, configuration, limits |
| [Explanation](docs/explanation/README.md) | How it is built and what protects it |

**Coming from 1.x?** Version 2 is a new server with an empty database and other addresses. [What to change](docs/how-to/move-from-1x.md).

## Work on it

Authority is written in Crystal on the [Azu toolkit](https://azutoolkit.org/), with a Nuxt console in `frontend/`. [Set up a copy](docs/how-to/develop.md), and read `AGENTS.md` for the rules the code follows.

MIT licence. Parts of the console come from [JoobQUI](https://github.com/azutoolkit/joobqui), see `frontend/README.md`.
