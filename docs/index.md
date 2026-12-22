# relay documentation

An optional store-and-forward relay for NATed idmesh peers. It moves opaque
envelopes between authorities that can only connect outbound.

- [API reference](api.md) - endpoints, token scopes, examples
- [Repository README](https://github.com/idmesh-labs/relay/blob/main/README.md) -
  run, Docker, tests
- [Configuration](https://github.com/idmesh-labs/relay/blob/main/config/example.toml)
- [`relay/relay.v`](https://github.com/idmesh-labs/relay/blob/main/relay/relay.v) -
  token auth, enqueue, inbox, ack
- [`relay/store.v`](https://github.com/idmesh-labs/relay/blob/main/relay/store.v) -
  SQLite queue
- [`relay/http.v`](https://github.com/idmesh-labs/relay/blob/main/relay/http.v) -
  veb endpoints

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

Authority: [authority](https://idmesh-labs.github.io/authority/) ·
Docs: [idmesh](https://idmesh-labs.github.io/idmesh/).
