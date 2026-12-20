// HTTP layer of the relay (veb).
module relay

import net.http
import time
import veb

// App is the veb application state.
pub struct App {
pub mut:
	svc RelayService
}

// Context is the veb request context.
pub struct Context {
	veb.Context
}

// ErrorResponse is the JSON error envelope.
pub struct ErrorResponse {
pub:
	error             string
	error_description string
}

// EnqueueInput is the enqueue request body.
pub struct EnqueueInput {
pub:
	to       string
	envelope string
}

// AckInput is the ack request body.
pub struct AckInput {
pub:
	ids []i64
}

// TokenInput is the admin token request body.
pub struct TokenInput {
pub:
	peer_id     string
	scopes      []string
	ttl_seconds i64
}

// TokenResponse returns a credential once.
pub struct TokenResponse {
pub:
	token      string
	expires_at i64
}

fn error_result(mut ctx Context, status http.Status, code string, description string) veb.Result {
	ctx.res.set_status(status)
	return ctx.json(ErrorResponse{
		error:             code
		error_description: description
	})
}

// header_token extracts a bearer token from the Authorization header.
pub fn header_token(ctx &Context) string {
	header := (ctx.get_header(.authorization) or { '' }).trim_space()
	if header.len < 8 || !header[..7].to_lower().starts_with('bearer ') {
		return ''
	}
	return header[7..].trim_space()
}

@['/healthz'; get]
pub fn (app &App) healthz(mut ctx Context) veb.Result {
	return ctx.text('ok')
}

@['/relay/v1/enqueue'; post]
pub fn (mut app App) enqueue(mut ctx Context) veb.Result {
	peer := app.svc.authenticate(header_token(ctx), 'send') or {
		return error_result(mut ctx, .unauthorized, 'unauthorized', err.msg())
	}
	input := ctx.bind[EnqueueInput]() or {
		return error_result(mut ctx, .bad_request, 'invalid_request', err.msg())
	}
	id := app.svc.enqueue(peer, input.to, input.envelope) or {
		return error_result(mut ctx, .bad_request, 'invalid_request', err.msg())
	}
	return ctx.json({
		'id': id
	})
}

@['/relay/v1/inbox'; get]
pub fn (mut app App) inbox(mut ctx Context) veb.Result {
	peer := app.svc.authenticate(header_token(ctx), 'receive') or {
		return error_result(mut ctx, .unauthorized, 'unauthorized', err.msg())
	}
	since := (ctx.query['since'] or { '0' }).i64()
	limit := (ctx.query['limit'] or { '100' }).int()
	messages := app.svc.inbox(peer, since, limit) or {
		return error_result(mut ctx, .internal_server_error, 'server_error', err.msg())
	}
	return ctx.json(messages)
}

@['/relay/v1/ack'; post]
pub fn (mut app App) ack(mut ctx Context) veb.Result {
	peer := app.svc.authenticate(header_token(ctx), 'receive') or {
		return error_result(mut ctx, .unauthorized, 'unauthorized', err.msg())
	}
	input := ctx.bind[AckInput]() or {
		return error_result(mut ctx, .bad_request, 'invalid_request', err.msg())
	}
	app.svc.ack(peer, input.ids) or {
		return error_result(mut ctx, .internal_server_error, 'server_error', err.msg())
	}
	return ctx.json({
		'acked': input.ids.len
	})
}

@['/admin/v1/tokens'; post]
pub fn (mut app App) admin_token(mut ctx Context) veb.Result {
	admin := ctx.get_custom_header('X-Admin-Token') or { '' }
	if app.svc.config.admin_token == '' || !constant_time_equals(admin, app.svc.config.admin_token) {
		return error_result(mut ctx, .unauthorized, 'unauthorized', 'X-Admin-Token required')
	}
	input := ctx.bind[TokenInput]() or {
		return error_result(mut ctx, .bad_request, 'invalid_request', err.msg())
	}
	ttl := if input.ttl_seconds <= 0 { 3600 } else { input.ttl_seconds }
	scopes := if input.scopes.len == 0 { ['send', 'receive'] } else { input.scopes }
	token := app.svc.issue_token(input.peer_id, scopes, ttl) or {
		return error_result(mut ctx, .bad_request, 'invalid_request', err.msg())
	}
	return ctx.json(TokenResponse{
		token:      token
		expires_at: time.unix_now() + ttl
	})
}

fn constant_time_equals(a string, b string) bool {
	if a.len != b.len {
		return false
	}
	mut diff := u8(0)
	for i in 0 .. a.len {
		diff |= a[i] ^ b[i]
	}
	return diff == 0
}
