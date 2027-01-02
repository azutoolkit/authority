---
description: Open the development dashboard of a running server from your machine, read-only.
---

# Look at production

The dashboard you know from development (requests, traces, SQL, errors) also opens on a deployed server, for the people you list. It is off until you list somebody, changes nothing unless you allow that too, and answers only on the machine or in the container the server runs in.

You need SSH into that place, an Ed25519 SSH key, and the Azu CLI, 0.14.0 or later.

## The first time

Say where the server runs:

```bash
azu connect deploy@auth-1.example.com
```

Compare the fingerprint it shows with the one your host publishes, and answer `yes`. The command then prints the one variable the server needs, with your public key in it:

```bash
REMOTE_DASHBOARD_PEOPLE="ana ssh-ed25519 AAAA..."
```

Give it to the server and restart it. The worker does not need it. Several people are separated by `;`.

- **On Render** the service needs a paid instance type: a free one has no SSH. Its SSH address, such as `srv-...@ssh.oregon.render.com`, is under **Connect**, **SSH**, and the variable goes under **Environment**. Render's [page on SSH](https://render.com/docs/ssh) lists the fingerprints of its hosts.
- **With Docker** the listener is inside the container, where an SSH server on the machine outside does not reach it. The image has no SSH server; it is prepared for a host that brings its own, as Render does.

Never publish port 7070, and never route a public address to it.

## Look

```bash
azu connect authority
```

It asks why, signs with your SSH key, and opens the browser. **Ctrl-C** ends the visit, and so does its time: an hour, or what you say with `--minutes`.

The opening of a visit is in the [audit log](../reference/audit-log.md) before anything is shown, with who looked and why. If it cannot be written, nobody gets in. Its end is recorded too, except when the process was killed during it.

## Who can get in

Whoever has SSH to the server and a key on the list, without asking anybody. Whoever can change the server's variables can put themselves on it. Both can already read `AUTHORITY_SECRETS_KEY`, so this gives them little that is new, but keep that group small.

To have a second person agree to each visit, name who may approve:

```bash
REMOTE_DASHBOARD_APPROVERS="sam ssh-ed25519 AAAA..."
```

`azu connect` then prints a request to send to one of them, who reads and signs it with `azu approve`. Nobody approves their own. [Inspect production from your machine](https://azutoolkit.org/docs/azu/how-to/deployment/inspect-production) has the details.

## What it shows

- **The server only.** Mail and jobs run in the worker, which has no dashboard.
- **From the moment somebody looks.** Requests and SQL are kept in memory while a visit lasts, and then forgotten.
- **Shapes, not contents.** Headers, cookies, forms and bodies are never kept. SQL is shown without its values and a path without its query, which is where codes and mailed links carry their secret. An error's message is free text, which Azu cleans as well as it can: treat the page as internal.
- **Nothing to change**, unless you [allow changes](#change-something).

A deploy or a restart ends the visit; run `azu connect` again.

## Change something

Looking changes nothing. To allow changes too, set this beside `REMOTE_DASHBOARD_PEOPLE` and restart:

```bash
REMOTE_DASHBOARD_EDIT=tasks
```

Then connect with `--edit`, which needs the azu CLI 0.15.0 or later:

```bash
azu connect authority --edit
```

The page has a red **EDIT MODE** bar. Press **Run** at a task: nothing has changed yet. Your terminal shows what would happen; answer `y`, and your SSH key signs exactly that. Where there are approvers, one of them signs each change instead, with `azu approve`.

| Task | What it does |
| --- | --- |
| `accounts:unlock` | Lifts the lock that failed sign-ins put on an account. It takes the email address, which the audit log and the server log keep |
| `housekeeping:run` | Deletes the sessions, codes and keys that have expired, and what agents asked for over 30 days ago, as the worker does every hour |

The [audit log](../reference/audit-log.md) has a change before it is made, with who asked and who signed. If it cannot be written, the change is not made.

## Turn it off

Remove `REMOTE_DASHBOARD_PEOPLE`, or set `REMOTE_DASHBOARD_ENABLED=false`, and restart the server.
