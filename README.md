# idmesh-relay

An optional store-and-forward relay for NATed idmesh peers: it lets two
authorities that can only make outbound connections exchange envelopes through
a node that both can reach.

The relay is a **dumb pipe**. It never parses an envelope, cannot forge one
(authorities sign them), and cannot read one when the authorities use JWE. It
can, however, refuse service or drop messages: that is the availability
trade-off you accept by using a relay.

## How it works

```
A (behind NAT) ──outbound──► relay ◄──outbound── B (behind NAT)
                               │
                               └─ SQLite queue keyed by recipient
```

- Each peer gets a scoped, expiring, revocable relay token
  (`send`, `receive`).
- `A` posts an opaque envelope addressed to `B`; the relay stores it.
- `B` polls its inbox (or acks after processing). Messages expire after a TTL.
- Authorities still verify each other's signatures and hash chains end to end;
  the relay's word is never trusted.

## HTTP API

| Method | Path | Auth | Purpose |
| --- | --- | --- | --- |
| GET | `/healthz` | - | Liveness |
| POST | `/relay/v1/enqueue` | token (`send`) | `{ "to": "idm:s2.corp", "envelope": "..." }` |
| GET | `/relay/v1/inbox?since=&limit=` | token (`receive`) | Pending envelopes |
| POST | `/relay/v1/ack` | token (`receive`) | `{ "ids": [1, 2] }` |
| POST | `/admin/v1/tokens` | `X-Admin-Token` | `{ "peer_id": "...", "scopes": [...], "ttl_seconds": 3600 }` |

Tokens are stored hashed; the plaintext is returned exactly once.

## Run

```sh
v -o relayd cmd/relayd
$env:IDMESH_ADMIN_TOKEN = 'change-me'   # PowerShell; export on Linux
./relayd --config config/example.toml
```

Issue a token for each authority:

```sh
curl -X POST -H "X-Admin-Token: change-me" -H "Content-Type: application/json" \
  -d '{"peer_id":"idm:s1.corp","scopes":["send","receive"]}' \
  http://127.0.0.1:8090/admin/v1/tokens
```

## Tests

```sh
v test relay
```

Covers token scopes, revocation and expiry, enqueue/inbox isolation between
recipients, ack scoping, self-send and size limits, and TTL purging.

## Docker

```sh
docker build -t idmesh/relay .
docker run -p 8090:8090 -v idmesh-relay-data:/data \
  -e IDMESH_ADMIN_TOKEN=change-me idmesh/relay
```

## Documentation

- [Architecture](../docs/architecture.md)
- [Transport](../docs/transport.md)
- [Threat model](../docs/threat-model.md)
