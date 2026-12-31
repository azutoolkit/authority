---
description: How often, how much and how long.
---

# Limits

| What | Limit | Counted for |
| --- | --- | --- |
| Sign-in attempts | 100 in 10 minutes | An address |
| Wrong passwords in a row | 5, then a lock of 15 minutes ([settings](configuration.md)) | An account |
| Codes of a second factor | 10 in 15 minutes | An account |
| Sign-ups | 20 an hour | An address |
| Password resets asked for | 20 an hour | An address |
| Mails with a link | 5 an hour | An account |
| Passwords typed again to confirm a change | 10 in 15 minutes | An account |
| Device sign-ins started | 60 in 10 minutes | An address |
| Device codes typed | 10 in 15 minutes | An account |
| Calls of an agent | 60 a minute | An agent |
| Changes of an agent that wait | 20, for a day | An agent |
| Live agent tokens | 20, for 365 days each | A person |
| Looks at production asked for | 10 an hour | A person |
| A look at production | 15 to 240 minutes, after 4 hours of waiting at most | |
| Body of a request to `/oauth/*` | 64 KiB | |
| Entries of a page in the administration API | 200 | |

Behind a proxy, addresses are right only with `TRUSTED_PROXIES`.

## How long things are kept

| What | Kept |
| --- | --- |
| Ended sessions | 30 days |
| Ended agent tokens | 90 days |
| Decided requests of agents | 30 days |
| Requests to look at production | 90 days |
| Audit log | For ever. Nothing deletes it |
