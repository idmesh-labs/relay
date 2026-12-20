// Relay service: token authentication, opaque envelope queueing and delivery.
//
// The relay is a dumb pipe. It cannot forge envelopes (authorities sign them),
// and it cannot read them when the authorities use JWE. It can refuse service;
// that is the explicit availability trade-off of using a relay.
module relay

import crypto.rand
import crypto.sha256
import encoding.base64
import time

// random_token returns a 256-bit URL-safe token.
fn random_token() !string {
	return base64.url_encode(rand.bytes(32)!)
}

// hash_token is what the database stores, never the token itself.
fn hash_token(token string) string {
	return sha256.hexhash(token)
}

// RelayService owns the store and the configuration.
pub struct RelayService {
mut:
	store  Store
	config Config
}

// new_relay_service builds a service.
pub fn new_relay_service(store Store, config Config) RelayService {
	return RelayService{
		store:  store
		config: config
	}
}

// issue_token creates a scoped credential for a peer and returns it once.
pub fn (mut r RelayService) issue_token(peer_id string, scopes []string, ttl_seconds i64) !string {
	if peer_id == '' {
		return error('idmesh relay: peer_id is required')
	}
	token := 'idmr_${random_token()!}'
	r.store.create_token(PeerToken{
		token_hash: hash_token(token)
		peer_id:    peer_id
		scopes:     scopes
		expires_at: time.unix_now() + ttl_seconds
	})!
	return token
}

// authenticate verifies a credential and its required scope.
pub fn (mut r RelayService) authenticate(token string, required_scope string) !PeerToken {
	if token == '' {
		return error('idmesh relay: missing token')
	}
	stored := r.store.find_token(hash_token(token))!
	if stored.revoked {
		return error('idmesh relay: token revoked')
	}
	if stored.expires_at < time.unix_now() {
		return error('idmesh relay: token expired')
	}
	if required_scope != '' && required_scope !in stored.scopes {
		return error('idmesh relay: token lacks scope ${required_scope}')
	}
	return stored
}

// enqueue accepts an opaque envelope for another peer.
pub fn (mut r RelayService) enqueue(token PeerToken, recipient string, envelope string) !i64 {
	if recipient == '' {
		return error('idmesh relay: recipient is required')
	}
	if recipient == token.peer_id {
		return error('idmesh relay: cannot send to yourself')
	}
	if envelope == '' {
		return error('idmesh relay: envelope is required')
	}
	if envelope.len > r.config.message_max_bytes {
		return error('idmesh relay: envelope exceeds ${r.config.message_max_bytes} bytes')
	}
	now := time.unix_now()
	return r.store.enqueue(RelayMessage{
		sender:     token.peer_id
		recipient:  recipient
		envelope:   envelope
		created_at: now
		expires_at: now + r.config.message_ttl_seconds
	})!
}

// inbox returns pending envelopes for the authenticated peer.
pub fn (mut r RelayService) inbox(token PeerToken, since i64, limit int) ![]RelayMessage {
	r.store.purge_expired()!
	cap := if limit <= 0 || limit > 500 { 100 } else { limit }
	return r.store.inbox(token.peer_id, since, cap)!
}

// ack marks envelopes as delivered for the authenticated peer.
pub fn (mut r RelayService) ack(token PeerToken, ids []i64) ! {
	r.store.ack(token.peer_id, ids)!
}
