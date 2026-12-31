---
description: Sign people in where there is no browser, with a code they type on their phone.
---

# Sign in from a device or command line

Register the application with the kind **Device or command line**. It needs no secret and no redirect address.

## 1. Ask for a code

```bash
curl https://auth.example.com/oauth/device/code -d client_id=$CLIENT_ID -d 'scope=openid profile'
```

```json
{
  "device_code": "3ebf734b…",
  "user_code": "D555-PVHP",
  "verification_uri": "https://auth.example.com/device",
  "verification_uri_complete": "https://auth.example.com/device?user_code=D555-PVHP",
  "expires_in": 900,
  "interval": 5
}
```

## 2. Show it

Show `user_code` and `verification_uri`, and `verification_uri_complete` as a QR code. The person signs in there, compares the code with the one on the device, and allows it.

![Connecting a device](../images/device.png)

## 3. Ask until they decided

Every `interval` seconds:

```bash
curl https://auth.example.com/oauth/token -d client_id=$CLIENT_ID -d device_code=$DEVICE_CODE \
  -d grant_type=urn:ietf:params:oauth:grant-type:device_code
```

| Answer | Do |
| --- | --- |
| `authorization_pending` | Wait and ask again |
| `slow_down` | Wait five seconds longer from now on |
| `access_denied` | They refused. Stop |
| `invalid_grant` | The code expired or was used. Start over with a new one |
| `access_token`, … | Done |

The scope `dashboard:observe` works differently: the person cannot allow it alone. See [Approve looks at production](production-access.md).
