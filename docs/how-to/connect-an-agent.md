---
description: Let an AI agent work on the server's accounts and applications, with a person deciding every change.
---

# Connect an AI agent

Authority offers its administration as tools over the Model Context Protocol (MCP) at `/mcp`. An agent acts for one person: it sees what they may see. When it wants to change something, the change waits in the console until a person allows it.

## Give the agent a token

For an agent on your own machine or server:

1. Open **Agents**, then **Tokens**, and make a token. Choose **Read**, or **Read, and ask for changes**.
2. Copy it. It starts with `agt_` and is shown once.
3. Add the server to your agent. In Claude Code:

```bash
claude mcp add --transport http authority https://auth.example.com/mcp --header "Authorization: Bearer $AGENT_TOKEN"
```

Other clients take the same address and header.

A token works for the days you chose, 365 at most. It ends sooner when you revoke it, change your password, are disabled or lose your role.

## Or let people connect it themselves

An application that signs people in may ask for the scope `authority:read`, or `authority:write` too. Its access token then opens `/mcp` for the person, as long as they allow the application. A token that is bound to a key (DPoP) is refused here.

## Decide what it asks for

![The Agents page](../images/agents.png)

A change waits under **Agents**, with the agent's name, the tool and what it would do. **Allow** or **Decline** it, with a note the agent gets to read. The worker makes an allowed change a moment later, as the agent, if its token still stands then.

- Someone who may manage the account or application in question decides; an agent never does.
- A request nobody decides on ends after a day.
- One agent may have 20 requests waiting.

Both the request and the decision are in the audit log, with the agent and the person it acts for.

## What it can never do

Agents cannot change roles, passwords, secrets, settings, keys or second factors, and cannot delete anything. Only a person in the console can. All tools are in the [reference](../reference/agent-tools.md).
