---
description: One sign-in for all your applications, on your own server.
---

# Introduction

Authority is an OAuth 2 and OpenID Connect server. People have one account and one place to sign in; your applications send them there and learn who they are, without ever seeing a password.

![The console's overview](images/overview.png)

## What you get

- **Sign-in pages** that work without JavaScript: password, second factor, password reset, sign-up when you allow it, and other providers such as Google and GitHub.
- **The protocols**, in their modern form only: authorization code with PKCE, refresh tokens that rotate, device codes, client credentials, token exchange, pushed requests and DPoP. There is no implicit or password grant.
- **A console** at `/ui/` for accounts, applications, scopes, sessions, permissions and settings, with an audit log.
- **Tools for AI agents** at `/mcp`. An agent sees what its person may see, and every change it asks for waits until a person allows it.

## How the pieces fit

```mermaid
flowchart LR
  App[Your application] -->|sends people to /oauth/authorize| Server[Authority]
  App -->|/oauth/token, /oauth/userinfo| Server
  Console[Console at /ui/] -->|/api/v1| Server
  Agent[AI agent] -->|/mcp| Server
  Server --> PG[(PostgreSQL)]
  Server --> Redis[(Redis)]
  Worker[authority worker] --> PG
  Worker --> Redis
```

Authority is written in Crystal on the [Azu toolkit](https://azutoolkit.org/): Azu for the web, CQL for the database, Authly for the protocols, JoobQ for the mail and the changes that wait.

## Where to start

- New here: [sign people in to your first application](tutorials/first-application.md).
- Putting it on a server: [run it in production](how-to/run-in-production.md).
- You have applications on Authority 1.x: [move them](how-to/move-from-1x.md).
- Looking something up: the [reference](reference/README.md).
