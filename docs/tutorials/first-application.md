---
description: Start Authority on your machine, register an application and sign in to it.
---

# Sign people in to your first application

You will start Authority, make yourself an account, register a small application and sign in to it. It takes about fifteen minutes, most of which the build takes.

You need [Docker](https://docs.docker.com/get-docker/) with Compose, and [Node](https://nodejs.org/) 18 or newer for the sample application.

## 1. Start the server

```bash
git clone https://github.com/azutoolkit/authority.git
cd authority
```

Authority does not start without its secrets. Make them once:

```bash
cat > .env.compose <<END
AUTHORITY_URL=http://localhost:4000
POSTGRES_PASSWORD=$(openssl rand -hex 16)
SESSION_SECRET=$(openssl rand -hex 32)
AUTHORITY_SECRETS_KEY=$(openssl rand -hex 32)
MAIL_URL=smtp://mailbox:1025?tls=none
END
```

`MAIL_URL` names a mailbox that catches every mail, so nothing leaves your machine. Build and start:

```bash
docker compose --env-file .env.compose --profile mailbox up -d --build
```

The server is up when this answers `"status":"ok"`:

```bash
curl http://localhost:4000/ready
```

## 2. Make your account

```bash
docker compose --env-file .env.compose exec server ./authority accounts:create ada@example.com "Ada Lovelace"
```

It asks for a password of at least 12 characters and answers `Created ada@example.com (super_admin)`: the first account runs the server.

## 3. Register the application

Open <http://localhost:4000/ui/clients/new> and sign in.

![The sign-in page](../images/sign-in.png)

1. Leave the kind at **Web application**.
2. Enter the name `Harbor`.
3. Enter the redirect address `http://localhost:3000/callback`. Authority sends people back to this address and to no other.
4. Select **Register**.

The console shows the application's secret this one time. Copy it, close the dialog, and copy the **Client id** from the page of the application.

## 4. Run the application

[`docs/tutorials/first-app.mjs`](first-app.mjs) is a whole web application in one file, without dependencies. Give it the two values:

```bash
CLIENT_ID=... CLIENT_SECRET=... node docs/tutorials/first-app.mjs
```

Open <http://localhost:3000> and select **Sign in with Authority**. You are signed in already, so it goes straight to the question:

![Harbor asks for permission](../images/consent.png)

Select **Allow**. You are back at the application, which now knows who you are:

```json
{
  "sub": "01MAMWHDKHDDYH0G1EZBBSSZ8E",
  "name": "Ada Lovelace",
  "updated_at": 1798144833,
  "email": "ada@example.com",
  "email_verified": true
}
```

## What happened

1. The application made a random `state` and a `code_verifier`, and sent the browser to `/oauth/authorize` with the state and a hash of the verifier.
2. You allowed it, and Authority sent the browser back with a `code` that works once, for a minute.
3. The application traded the code, its secret and the verifier for tokens at `/oauth/token`. Somebody who stole the code could not have: they do not know the verifier.
4. It asked `/oauth/userinfo` who you are, with the access token.

`sub` never changes and is the value to store for a person. The email address may change.

## Look around

- **Permissions** in the console lists what you just allowed. Revoke it there, and the application's tokens stop working.
- **Audit log** shows each step.

Stop everything with `docker compose --env-file .env.compose --profile mailbox down`. Add `-v` to delete the data too.

## Next

- [Protect your API](../how-to/protect-an-api.md) with the access tokens.
- [Run it in production](../how-to/run-in-production.md).
