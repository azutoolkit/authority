---
description: The parts of Authority and why they are apart.
---

# How it is built

Authority is one program that runs in two ways: as the server, which answers requests, and as the worker, which does what nobody waits for.

```mermaid
flowchart TB
  subgraph Server
    Pages[Sign-in pages<br>/sign-in, /device, …]
    OAuth[Protocols<br>/oauth/*, /.well-known/*]
    API[Administration API<br>/api/v1]
    UI[Console<br>/ui/, static files]
    MCP[Tools for agents<br>/mcp]
  end
  Pages & OAuth & API & MCP --> Services[Services: accounts, applications, sessions, audit]
  Worker --> Services
  Services --> PG[(PostgreSQL)]
  Services --> Redis[(Redis)]
```

## Four doors, one set of rules

People, applications, the console and agents come in through different doors, and each door recognises its callers in one way only:

| Door | Recognises | By |
| --- | --- | --- |
| Pages, administration API | A person | The browser's session |
| `/oauth/*` | An application | Its id and secret, or PKCE |
| `/mcp` | An agent | A bearer token. It never reads a cookie |

Behind them are the same services. They check who asks, write the audit log and protect the last super admin, so a rule cannot hold at one door and be missing at another.

## Why the sign-in pages are not part of the console

The console is a Nuxt application of static files that draws itself in the browser. The pages where people sign in and allow applications are plain HTML from the server. They are what everybody sees, on every device, so they work without JavaScript and load nothing they do not need. Both use the same design.

## What is kept where

**PostgreSQL** holds everything that must last: accounts, applications, permissions, sessions, revoked tokens, signing keys, settings and the audit log. A restart of Redis brings no revoked token back.

**Redis** holds what lives for minutes (counted attempts, parameters pushed ahead, the state of a sign-in elsewhere) and the work of the worker: mail that waits to be sent, and changes that wait for a person. That is why it should write to disk.

**Access and refresh tokens** are kept nowhere. They are signed, so the server needs to remember only the ones that ended early.

## What Authority does itself

[Authly](https://github.com/azutoolkit/authly) speaks the protocols: it checks codes, secrets and proofs, and makes the tokens. Authority decides everything around that: who the people and applications are, what was allowed, and whether a token still stands. When it refuses a token, Authly sees one it does not know, so there is one way to say no.
