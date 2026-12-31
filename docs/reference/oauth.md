---
description: The endpoints applications call, their parameters and their errors.
---

# OAuth and OpenID Connect

`/.well-known/openid-configuration` describes all of this for a program, and `/.well-known/oauth-authorization-server` is the same document.

## Endpoints

| Endpoint | Does |
| --- | --- |
| `GET /oauth/authorize` | Signs a person in, asks for permission, returns a code |
| `POST /oauth/par` | Takes the parameters of `/oauth/authorize` ahead ([RFC 9126](https://www.rfc-editor.org/rfc/rfc9126)). Answers a `request_uri`, good for 90 seconds |
| `POST /oauth/token` | Gives tokens for a grant |
| `GET /oauth/userinfo` | Says who the person of an access token is |
| `POST /oauth/introspect` | Says whether a token counts ([RFC 7662](https://www.rfc-editor.org/rfc/rfc7662)). Only for applications with a secret |
| `POST /oauth/revoke` | Ends a token ([RFC 7009](https://www.rfc-editor.org/rfc/rfc7009)) |
| `POST /oauth/device/code` | Starts a device's sign-in ([RFC 8628](https://www.rfc-editor.org/rfc/rfc8628)) |
| `GET /oauth/logout` | Signs a person out |
| `GET /.well-known/jwks.json` | The public keys that check tokens |

`POST` takes a form (`application/x-www-form-urlencoded`) of at most 64 KiB. Every endpoint but `/oauth/authorize` and `/oauth/logout` may be called from any website and reads no cookie.

## How an application proves who it is

| Kind | How |
| --- | --- |
| With a secret | `Authorization: Basic`, or `client_id` and `client_secret` in the form |
| Without | `client_id` in the form |

## `/oauth/authorize`

| Parameter | |
| --- | --- |
| `response_type` | `code`. Required |
| `client_id` | Required |
| `redirect_uri` | Required. Exactly as registered; on `localhost` the port may differ |
| `code_challenge`, `code_challenge_method` | Required. The method is `S256` |
| `scope` | Separated by spaces, from those the application is registered for |
| `state` | Comes back unchanged. Always send one and check it |
| `nonce` | Comes back in the ID token |
| `prompt` | `none` (never show a page), `login` (sign in again), `consent` (ask again) |
| `request_uri` | From `/oauth/par`. Then only `client_id` is needed besides |

The browser comes back with `code` and `state`, or with `error` and `state`:

| Error | Means |
| --- | --- |
| `access_denied` | The person refused |
| `login_required` | `prompt=none`, and nobody is signed in |
| `consent_required` | `prompt=none`, and the person has not allowed this yet |
| `invalid_scope` | A scope the application is not registered for |
| `invalid_target` | `resource` is not supported |

A wrong `client_id` or `redirect_uri` is shown to the person as a page: Authority sends nobody to an address it does not know.

Once allowed, a person is not asked again for the same scopes. An application on the person's own machine is the exception, because any program there can pretend to be it.

## Grants at `/oauth/token`

| `grant_type` | Send | Register it for |
| --- | --- | --- |
| `authorization_code` | `code`, `redirect_uri`, `code_verifier` | Sign in with a browser |
| `refresh_token` | `refresh_token` | Stay signed in |
| `urn:ietf:params:oauth:grant-type:device_code` | `device_code` | Sign in from a device |
| `client_credentials` | `scope` | Act for itself. Needs a secret |
| `urn:ietf:params:oauth:grant-type:token-exchange` | `subject_token`, `subject_token_type`, `scope` | Act for people. Needs a secret |

Errors are JSON with the reason in `error`:

| Error | Means |
| --- | --- |
| `invalid_client` | The id or secret is wrong, or the application is disabled |
| `invalid_grant` | The code or refresh token is unknown, expired or used, or does not belong here |
| `invalid_request` | Something is missing |
| `unauthorized_client` | The application is not registered for this grant, or the person did not allow it to act for them |
| `authorization_pending`, `slow_down`, `access_denied` | [Devices](../how-to/devices.md) |
| `invalid_dpop_proof` | The `DPoP` header does not prove the key |

## Scopes

| Scope | People read | Gives |
| --- | --- | --- |
| `openid` | Know who you are: your account, name and email address | An ID token, and everything below at `/oauth/userinfo` |
| `profile` | See your name and picture | `name`, `picture`, `updated_at` |
| `email` | See your email address | `email`, `email_verified` |
| `offline_access` | Keep access while you are not using it | Nothing more: whether an application gets refresh tokens is part of its registration |
| `authority:read` | Read accounts, applications and the audit log of this server for you, as far as you may | [Tools](agent-tools.md) that read |
| `authority:write` | Ask for changes to accounts and applications of this server for you; a person decides each one | All tools |
| `dashboard:observe` | Look at the dashboard of a deployed application, once somebody approved it | The dashboard of one deployment, once [somebody else approved](../how-to/production-access.md) |

Add your own under **Scopes** in the console: up to 100 letters, digits and `: . _ / -`, with a sentence people read when an application asks for it.

## Not supported

The implicit and password grants, `response_mode` other than `query`, `max_age`, `resource` other than for `dashboard:observe`, encrypted tokens, and registration of applications by themselves.
