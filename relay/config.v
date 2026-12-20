// Relay configuration: TOML file plus IDMESH_* environment overrides.
module relay

import os
import toml

// load_config reads a TOML file (when present), applies env overrides and
// derives the default database path.
pub fn load_config(path string) !Config {
	mut config := Config{}
	if os.exists(path) {
		config = toml.decode[Config](os.read_file(path)!)!
	}
	defaults := Config{}
	config.node_id = env_or(config.node_id, 'IDMESH_NODE_ID')
	config.listen = env_or(config.listen, 'IDMESH_LISTEN')
	config.data_dir = env_or(config.data_dir, 'IDMESH_DATA_DIR')
	config.db_path = env_or(config.db_path, 'IDMESH_DB_PATH')
	config.admin_token = env_or(config.admin_token, 'IDMESH_ADMIN_TOKEN')
	if config.message_ttl_seconds == 0 {
		config.message_ttl_seconds = defaults.message_ttl_seconds
	}
	if config.message_max_bytes == 0 {
		config.message_max_bytes = defaults.message_max_bytes
	}
	if config.db_path == '' {
		config.db_path = os.join_path(config.data_dir, 'relay.db')
	}
	return config
}

fn env_or(fallback string, name string) string {
	value := os.getenv(name)
	return if value == '' { fallback } else { value }
}

// ListenAddr is a parsed host:port.
pub struct ListenAddr {
pub:
	host string
	port int
}

// parse_listen splits `host:port`.
pub fn parse_listen(value string) !ListenAddr {
	index := value.last_index(':') or { -1 }
	if index <= 0 {
		return error('idmesh relay: listen must be host:port')
	}
	port := value[index + 1..].int()
	if port <= 0 || port > 65535 {
		return error('idmesh relay: invalid port')
	}
	return ListenAddr{
		host: value[..index]
		port: port
	}
}

// flag_value returns the argument after a flag.
pub fn flag_value(args []string, name string) ?string {
	for i, arg in args {
		if arg == name && i + 1 < args.len {
			return args[i + 1]
		}
	}
	return none
}
