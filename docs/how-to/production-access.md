---
description: Let people look at the dashboard of a running deployment, once somebody else approved it.
---

# Approve looks at production

An application built with Azu can show its dev dashboard to somebody on another machine. Authority decides who: a person asks from their command line and says why, and somebody else lets them in for a while. The dashboard shows and changes nothing.

## Set it up once

You need the role super admin for the first step, and admin for the other two.

1. Open **Production access**, then **Deployments**, and add the deployment. **Address** is what the application has in `REMOTE_DASHBOARD_URL`. Give every deployment an address of its own: a token for staging must not open production.
2. Register an application for the command line. Choose the kind **Device or command line** and the scope `dashboard:observe`, and nothing else. One is enough for all deployments. People need its client id.
3. Register an application for the deployment. Choose a kind with a secret. The deployment uses its id and secret to ask whether a token still counts, and for nothing else.

Then say under **People** who may ask and who approves. These are names on a list, not roles: an approver can be an ordinary user here. Name at least two who approve, because nobody approves their own request, not even a super admin.

The application's side is in Azu's guide, [Inspect production from your machine](https://azutoolkit.org/docs/azu/how-to/deployment/inspect-production).

## Decide on a request

Everybody who may approve gets a mail. Open **Production access**:

![Production access](../images/production-access.png)

1. Read who asks, for which deployment and why. Ask them if you did not expect it.
2. **Approve** with your password, or **Refuse** and say why. Approving needs two-factor authentication on your account.

The first answer counts. A request nobody answers in 4 hours is gone.

What you allow: requests, errors, traces, jobs, queries and settings' names of the running application. Values that visitors sent are taken out before they are stored. The text of an error or a log line is only cleaned as far as a program can, so treat what they see as confidential.

## End it early

**End it now** stops the dashboard within 15 seconds. The person may, everybody who approves for that deployment, and every admin. These end it too:

- the deployment is switched off, deleted or gets another address,
- the person is taken off it, is disabled or gets a new password,
- the application of the command line is disabled.

## When the command line was closed

The person signs in again and chooses **Go on**. Nobody has to approve again while the time lasts. The connection before it stops.

## When something does not work

| You see | Do |
| --- | --- |
| You are not one of those who may ask | A super admin adds you under **People** |
| Nobody else may approve access | Name a second approver |
| `invalid_target` at the command line | The deployment is not listed, is switched off, or has another address |
| `invalid_scope` | The application asks for more than `dashboard:observe`, or was not registered for it |
| Authority itself is down | Nobody gets in, and open dashboards stop. Use your logs, or a shell on the server |

There is no way around the approval. Everything is in the [audit log](../reference/audit-log.md) under `dashboard_access.`, and the deployment keeps a record of its own.
