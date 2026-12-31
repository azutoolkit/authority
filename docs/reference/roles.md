---
description: What each role may do in the console and the administration API.
---

# Roles

Every role may sign in to applications and manage their own account. Roles are about Authority itself; what somebody may do in your application is yours to decide.

| | User | Viewer | Admin | Super admin |
| --- | :-: | :-: | :-: | :-: |
| Own account, sessions and permissions | ✓ | ✓ | ✓ | ✓ |
| Read the console: accounts, applications, audit log | | ✓ | ✓ | ✓ |
| Make tokens for their own agents | | ✓ | ✓ | ✓ |
| Change accounts, applications, scopes, settings, providers | | | ✓ | ✓ |
| Decide on what agents ask for | | | ✓ | ✓ |
| See everyone's looks at production, and the deployments | | ✓ | ✓ | ✓ |
| End anybody's look at production | | | ✓ | ✓ |
| Download the audit log | | | ✓ | ✓ |
| Manage super admins, and make them | | | | ✓ |
| Change the signing keys | | | | ✓ |
| Say which deployments may be looked at, who asks and who approves | | | | ✓ |

- Nobody manages an account above their own role, or gives out a role above it.
- No role approves a [look at production](../how-to/production-access.md). Whom the deployment names does, also an ordinary user, and never for themselves.
- The last super admin cannot be deleted, disabled or given another role.
