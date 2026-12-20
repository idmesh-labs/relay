// Domain models of the idmesh relay.
module relay

// PeerToken authorizes a peer to send and receive envelopes (stored hashed).
pub struct PeerToken {
pub:
	token_hash string
	peer_id    string
	scopes     []string
	expires_at i64
	revoked    bool
}

// RelayMessage is one opaque envelope waiting for its recipient.
pub struct RelayMessage {
pub:
	id         i64
	sender     string
	recipient  string
	envelope   string
	created_at i64
	expires_at i64
	delivered  bool
}

// Config is the relay runtime configuration.
pub struct Config {
pub mut:
	node_id             string = 'idm:relay'
	listen              string = '127.0.0.1:8090'
	data_dir            string = './data'
	db_path             string
	admin_token         string
	message_ttl_seconds i64 = 7 * 86400
	message_max_bytes   int = 256 * 1024
}
