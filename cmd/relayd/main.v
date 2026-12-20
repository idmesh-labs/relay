module main

import os
import relay
import veb

fn main() {
	args := os.args[1..]
	if '--version' in args {
		println('relayd 0.1.0')
		return
	}
	config_path := relay.flag_value(args, '--config') or { 'config/example.toml' }
	mut config := relay.load_config(config_path) or {
		eprintln('relayd: ${err.msg()}')
		exit(1)
	}
	if config.admin_token == '' {
		eprintln('relayd: admin_token is required (config key admin_token or IDMESH_ADMIN_TOKEN)')
		exit(1)
	}
	os.mkdir_all(config.data_dir) or {}
	mut store := relay.open_store(config.db_path) or {
		eprintln('relayd: ${err.msg()}')
		exit(1)
	}
	service := relay.new_relay_service(store, config)
	mut app := &relay.App{
		svc: service
	}
	addr := relay.parse_listen(config.listen) or {
		eprintln('relayd: ${err.msg()}')
		exit(1)
	}
	println('relayd 0.1.0: ${config.node_id} listening on http://${addr.host}:${addr.port}')
	veb.run_at[relay.App, relay.Context](mut app, veb.RunParams{
		family: .ip
		host:   addr.host
		port:   addr.port
	}) or {
		eprintln('relayd: ${err.msg()}')
		exit(1)
	}
}
