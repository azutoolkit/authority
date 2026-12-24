---
description: Trade a person's token for one that lets another application act for them.
---

# Let an application act for people

Your website passes work to another application, such as an agent, that calls an API for the person. Do not hand it the person's token: trade it for one that says who acts for whom ([RFC 8693](https://www.rfc-editor.org/rfc/rfc8693)).

## Register the application that acts

It needs a secret, **Act for people**, and one way for people to allow it, such as **Sign in with a browser**. Give it the scopes it may use.

## People allow it once

Each person signs in to that application itself and allows the scopes. That the website holds a token of theirs is not enough: Authority refuses the trade until they did.

## Trade

The acting application sends the token it was given, with its own id and secret:

```bash
curl https://auth.example.com/oauth/token -u "$AGENT_ID:$AGENT_SECRET" \
  -d grant_type=urn:ietf:params:oauth:grant-type:token-exchange \
  -d subject_token=$TOKEN_OF_THE_PERSON \
  -d subject_token_type=urn:ietf:params:oauth:token-type:access_token \
  -d scope=reports:read
```

In the new token `sub` is the person and `act.sub` the application that acts. It gets no refresh token.

An API that receives it should write both to its log, and may refuse some actions when `act` is there.

## End it

The person revokes the permission of the acting application under **Your account**, or an administrator does under **Permissions**. The tokens it got this way stop working at Authority at once.
