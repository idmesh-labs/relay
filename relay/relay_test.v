module relay

fn test_token_lifecycle() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{})
	token := svc.issue_token('idm:s2.corp', ['send', 'receive'], 3600)!
	assert token.starts_with('idmr_')
	peer := svc.authenticate(token, 'send')!
	assert peer.peer_id == 'idm:s2.corp'
	assert peer.scopes == ['send', 'receive']
	svc.authenticate(token, 'admin') or {
		assert err.msg().contains('lacks scope')
		return
	}
	assert false
}

fn test_revoked_and_expired_tokens() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{})
	revoked := svc.issue_token('idm:s2.corp', ['send'], 3600)!
	svc.store.revoke_peer('idm:s2.corp')!
	svc.authenticate(revoked, '') or {
		assert err.msg().contains('revoked')
		return
	}
	assert false
}

fn test_expired_token() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{})
	token := svc.issue_token('idm:s2.corp', ['send'], -1)!
	svc.authenticate(token, '') or {
		assert err.msg().contains('expired')
		return
	}
	assert false
}

fn test_enqueue_inbox_ack_isolation() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{})
	token_b := svc.issue_token('idm:s2.corp', ['send', 'receive'], 3600)!
	token_c := svc.issue_token('idm:s3.corp', ['receive'], 3600)!
	peer_b := svc.authenticate(token_b, 'send')!
	peer_c := svc.authenticate(token_c, 'receive')!
	id := svc.enqueue(peer_b, 'idm:s3.corp', 'opaque-envelope')!
	assert id == 1
	messages := svc.inbox(peer_c, 0, 10)!
	assert messages.len == 1
	assert messages[0].envelope == 'opaque-envelope'
	assert messages[0].sender == 'idm:s2.corp'
	assert messages[0].recipient == 'idm:s3.corp'
	// The sender has nothing to receive.
	assert svc.inbox(peer_b, 0, 10)!.len == 0
	// Ack is scoped to the recipient.
	svc.ack(peer_c, [id])!
	assert svc.inbox(peer_c, 0, 10)!.len == 0
}

fn test_enqueue_rejects_self_and_oversized() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{ message_max_bytes: 8 })
	token := svc.issue_token('idm:s2.corp', ['send'], 3600)!
	peer := svc.authenticate(token, 'send')!
	svc.enqueue(peer, 'idm:s2.corp', 'x') or {
		assert err.msg().contains('yourself')
		return
	}
	assert false
}

fn test_oversized_envelope() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{ message_max_bytes: 8 })
	token := svc.issue_token('idm:s2.corp', ['send'], 3600)!
	peer := svc.authenticate(token, 'send')!
	svc.enqueue(peer, 'idm:s3.corp', 'this-is-too-long') or {
		assert err.msg().contains('exceeds')
		return
	}
	assert false
}

fn test_expired_messages_are_purged() ! {
	mut store := open_store(':memory:')!
	defer {
		store.close() or {}
	}
	mut svc := new_relay_service(store, Config{ message_ttl_seconds: -1 })
	token_b := svc.issue_token('idm:s2.corp', ['send'], 3600)!
	token_c := svc.issue_token('idm:s3.corp', ['receive'], 3600)!
	peer_b := svc.authenticate(token_b, 'send')!
	peer_c := svc.authenticate(token_c, 'receive')!
	svc.enqueue(peer_b, 'idm:s3.corp', 'gone')!
	assert svc.store.message_count()! == 1
	assert svc.inbox(peer_c, 0, 10)!.len == 0
	assert svc.store.message_count()! == 0
}
