# API reference

Base URL `http(s)://<listen>`, default `http://127.0.0.1:8090`.

## Authentication

Peer tokens are issued by an administrator and returned once:

```sh
curl -X POST -H "X-Admin-Token: change-me" -H "Content-Type: application/json" \
  -d '{"peer_id":"idm:s1.corp","scopes":["send","receive"],"ttl_seconds":3600}' \
  http://127.0.0.1:8090/admin/v1/tokens
```

```json
{ "token": "idmr_...", "expires_at": 1766003600 }
```

Send it as `Authorization: Bearer idmr_...`. Scopes: `send`, `receive`.

## Endpoints

| Method | Path | Auth | Body | Response |
| --- | --- | --- | --- | --- |
| GET | `/healthz` | - | - | `ok` |
| POST | `/relay/v1/enqueue` | `send` | `{ "to": "idm:s3.corp", "envelope": "..." }` | `{ "id": 1 }` |
| GET | `/relay/v1/inbox?since=0&limit=100` | `receive` | - | `[RelayMessage]` |
| POST | `/relay/v1/ack` | `receive` | `{ "ids": [1, 2] }` | `{ "acked": 2 }` |
| POST | `/admin/v1/tokens` | `X-Admin-Token` | `{ "peer_id", "scopes", "ttl_seconds" }` | `{ "token", "expires_at" }` |

## Message

```json
{
  "id": 1,
  "sender": "idm:s2.corp",
  "recipient": "idm:s3.corp",
  "envelope": "opaque-envelope",
  "created_at": 1797781198,
  "expires_at": 1798385998,
  "delivered": false
}
```

The `envelope` is opaque to the relay: an authority-signed (and optionally JWE
encrypted) string.

## Errors

```json
{ "error": "unauthorized", "error_description": "idmesh relay: token expired" }
```

| Status | Meaning |
| --- | --- |
| 400 | Invalid body, self-send, oversized envelope |
| 401 | Missing, invalid, revoked or expired token, or missing scope |
| 500 | Storage failure |

## Limits

- `message_max_bytes` (default 256 KiB) per envelope.
- `message_ttl_seconds` (default 7 days); expired messages are purged on inbox
  reads.
- `limit` is capped at 500 (default 100).
