---
description: The tasks of the authority binary.
---

# Command line

| Command | Does |
| --- | --- |
| `authority` | Starts the server, after applying pending migrations |
| `authority worker` | Sends the mail, makes the changes agents were allowed, and deletes what has expired, every hour |
| `authority accounts:create EMAIL NAME [--role ROLE]` | Makes an account with a verified address. The first one is a super admin unless `--role` says otherwise, later ones are users |
| `authority accounts:role EMAIL ROLE` | Changes a role |
| `authority accounts:password EMAIL` | Sets a password, unlocks the account and ends its sessions |
| `authority accounts:unlock EMAIL` | Lifts a lock |
| `authority db:migrate` | Applies pending migrations and stops |

`ROLE` is `user`, `viewer`, `admin` or `super_admin`. The tasks need the same environment as the server and are recorded in the audit log.

A password is asked for, or read from `AUTHORITY_ACCOUNT_PASSWORD` for scripts.

| Exit code | |
| --- | --- |
| 0 | Done |
| 1 | Refused. The reason is on standard error |
| 2 | The command was wrong. Nothing changed |
