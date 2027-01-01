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
| Download the audit log | | | ✓ | ✓ |
| Manage super admins, and make them | | | | ✓ |
| Change the signing keys | | | | ✓ |

- Nobody manages an account above their own role, or gives out a role above it.
- The last super admin cannot be deleted, disabled or given another role.
