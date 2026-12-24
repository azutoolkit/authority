---
description: The tools of the MCP server at /mcp.
---

# Tools for agents

`POST /mcp` with `Authorization: Bearer <token>`, where the token is an [agent token or an access token](../how-to/connect-an-agent.md). It speaks the protocol versions the [Azu MCP server](https://azutoolkit.org/docs/) does, over HTTP.

| Tool | Does | Waits for a person |
| --- | --- | --- |
| `overview_show` | Count accounts, applications, sessions and the sign-ins of two weeks | |
| `users_list`, `users_show` | List accounts, show one | |
| `users_identities` | List the other providers an account signs in with | |
| `applications_list`, `applications_show` | List applications, show one | |
| `scopes_list` | List what applications may ask people for | |
| `sessions_list` | List who is signed in | |
| `permissions_list` | List what people allowed applications | |
| `audit_list` | Read the audit log | |
| `users_invite` | Make an account with the role `user` and mail its owner an invitation | Yes |
| `users_unlock` | Unlock an account | Yes |
| `users_end_sessions` | Sign an account out everywhere | Yes |
| `applications_disable` | Disable an application | Yes |

## What an agent may see and ask

| Token | Acts as |
| --- | --- |
| **Read**, `authority:read` | Its person, but a viewer at most |
| **Read, and ask for changes**, `authority:write` | Its person, but an administrator at most |

An agent never has more than its person. Everything else the server can do is closed to agents, whatever their person's role.

## A change that waits

The call answers at once that it waits for a person. In the console it is **waiting** until somebody decides, then **done**, **declined**, **expired** or **failed**. Do not call the tool again meanwhile: that asks for the change twice.
