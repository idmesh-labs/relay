// SQLite persistence for the relay. Values are quoted by q() before they
// reach SQL, the single audited injection boundary.
module relay

import db.sqlite
import time

// Store wraps the SQLite connection.
pub struct Store {
mut:
	db sqlite.DB
}

// q quotes a string as an SQL literal.
pub fn q(value string) string {
	return "'" + value.replace("'", "''") + "'"
}

fn row_str(row sqlite.Row, index int) string {
	if index < row.vals.len {
		return row.vals[index]
	}
	return ''
}

fn row_int(row sqlite.Row, index int) i64 {
	return row_str(row, index).i64()
}

// open_store opens (or creates) the relay database.
pub fn open_store(path string) !Store {
	db := sqlite.connect(path)!
	mut store := Store{ db: db }
	store.migrate()!
	return store
}

// close closes the database.
pub fn (mut s Store) close() ! {
	s.db.close()!
}

fn (mut s Store) migrate() ! {
	s.db.exec('PRAGMA journal_mode = WAL;')!
	s.db.exec('PRAGMA busy_timeout = 5000;')!
	statements := [
		"CREATE TABLE IF NOT EXISTS relay_tokens (
			token_hash TEXT PRIMARY KEY, peer_id TEXT NOT NULL, scopes TEXT NOT NULL DEFAULT '',
			expires_at INTEGER NOT NULL, revoked INTEGER NOT NULL DEFAULT 0)",
		'CREATE TABLE IF NOT EXISTS messages (
			id INTEGER PRIMARY KEY AUTOINCREMENT, sender TEXT NOT NULL,
			recipient TEXT NOT NULL, envelope TEXT NOT NULL,
			created_at INTEGER NOT NULL, expires_at INTEGER NOT NULL,
			delivered INTEGER NOT NULL DEFAULT 0)',
		'CREATE INDEX IF NOT EXISTS messages_recipient ON messages (recipient, id)',
	]
	for statement in statements {
		s.db.exec(statement)!
	}
}

// create_token stores a hashed peer credential.
pub fn (mut s Store) create_token(token PeerToken) ! {
	s.db.exec('INSERT INTO relay_tokens (token_hash, peer_id, scopes, expires_at, revoked)
		VALUES (${q(token.token_hash)}, ${q(token.peer_id)}, ${q(token.scopes.join(' '))}, ${token.expires_at}, ${int(token.revoked)});')!
}

// find_token returns a stored credential.
pub fn (mut s Store) find_token(token_hash string) !PeerToken {
	rows := s.db.exec('SELECT token_hash, peer_id, scopes, expires_at, revoked FROM relay_tokens
		WHERE token_hash = ${q(token_hash)} LIMIT 1;')!
	if rows.len == 0 {
		return error('idmesh relay: unknown token')
	}
	row := rows[0]
	scopes := row_str(row, 2)
	return PeerToken{
		token_hash: row_str(row, 0)
		peer_id:    row_str(row, 1)
		scopes:     if scopes == '' { []string{} } else { scopes.split(' ') }
		expires_at: row_int(row, 3)
		revoked:    row_str(row, 4) == '1'
	}
}

// revoke_peer revokes every token of a peer.
pub fn (mut s Store) revoke_peer(peer_id string) ! {
	s.db.exec('UPDATE relay_tokens SET revoked = 1 WHERE peer_id = ${q(peer_id)};')!
}

// enqueue stores an envelope and returns its id.
pub fn (mut s Store) enqueue(message RelayMessage) !i64 {
	s.db.exec('INSERT INTO messages (sender, recipient, envelope, created_at, expires_at, delivered)
		VALUES (${q(message.sender)}, ${q(message.recipient)}, ${q(message.envelope)}, ${message.created_at}, ${message.expires_at}, ${int(message.delivered)});')!
	rows := s.db.exec('SELECT last_insert_rowid();')!
	return row_int(rows[0], 0)
}

fn message_from_row(row sqlite.Row) RelayMessage {
	return RelayMessage{
		id:         row_int(row, 0)
		sender:     row_str(row, 1)
		recipient:  row_str(row, 2)
		envelope:   row_str(row, 3)
		created_at: row_int(row, 4)
		expires_at: row_int(row, 5)
		delivered:  row_str(row, 6) == '1'
	}
}

// inbox returns undelivered, unexpired messages of a recipient after a cursor.
pub fn (mut s Store) inbox(recipient string, since i64, limit int) ![]RelayMessage {
	rows := s.db.exec('SELECT id, sender, recipient, envelope, created_at, expires_at, delivered
		FROM messages WHERE recipient = ${q(recipient)} AND id > ${since}
		AND delivered = 0 AND expires_at > ${time.unix_now()}
		ORDER BY id LIMIT ${limit};')!
	return rows.map(message_from_row(it))
}

// ack marks messages as delivered, only for their recipient.
pub fn (mut s Store) ack(recipient string, ids []i64) ! {
	for id in ids {
		s.db.exec('UPDATE messages SET delivered = 1 WHERE id = ${id} AND recipient = ${q(recipient)};')!
	}
}

// purge_expired deletes expired messages.
pub fn (mut s Store) purge_expired() ! {
	s.db.exec('DELETE FROM messages WHERE expires_at <= ${time.unix_now()};')!
}

// message_count returns stored messages (tests and metrics).
pub fn (mut s Store) message_count() !i64 {
	rows := s.db.exec('SELECT COUNT(*) FROM messages;')!
	return row_int(rows[0], 0)
}
