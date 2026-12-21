# relay documentation

An optional store-and-forward relay for NATed idmesh peers. It moves opaque
envelopes between authorities that can only connect outbound.

## Start here

- [README](../README.md) - API table, tokens, run, Docker, tests
- [Configuration](../config/example.toml)
- [`relay/relay.v`](../relay/relay.v) - token auth, enqueue, inbox, ack
- [`relay/store.v`](../relay/store.v) - SQLite queue
- [`relay/http.v`](../relay/http.v) - veb endpoints

## Security posture

The relay is a dumb pipe: it never parses an envelope, cannot forge one (the
authorities sign them) and cannot read one when the authorities use JWE. It can
refuse service or drop messages - that is the availability trade-off of using
it. Tokens are scoped (`send`, `receive`), expiring, revocable and stored
hashed.

## Tests

`v test relay` covers scopes, revocation, expiry, recipient isolation, ack
scoping, size limits and TTL purging. The HTTP API was smoke-tested with a
running daemon.

## Family

Authority: [authority](https://github.com/idmesh-labs/authority) ·
Docs: [idmesh](https://github.com/idmesh-labs/idmesh).
