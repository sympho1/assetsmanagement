module main

import os
import log

fn load_env() {
	env_file := '../.env'
	if os.exists(env_file) {
		log.info('Fichier env chargé !')
		content := os.read_file(env_file) or { return }
		lines := content.split_into_lines()

		for line in lines {
			if line.contains('='){
				parts := line.split('=')
				if parts.len == 2 {
					key := parts[0].trim_space()
					value := parts[1].trim_space()
					os.setenv(key, value, true)
				}
			}
		}
	}

	// Valeurs par défaut
	defaults := {
		'DB_HOST':  'localhost'
		'DB_PORT':  '5432'
		'DB_USER':  'yaday'
		'DB_NAME':  'sysnotif_db'
		'WS_PORT':  '8765'
		'API_PORT': '8000'
	}

	log.info('load env vars...')

	for key, default_value in defaults {
		if os.getenv(key) == '' {
			os.setenv(key, default_value, true)
		}
		println('${key}: ${os.getenv(key)}')
	}
}

