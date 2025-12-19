module config

import os
import log

pub enum Environment {
	development
	staging
	production
}

pub struct AppConfig {
	pub:
	// Environment
	env                 Environment
	is_production       bool
	is_development      bool

	// Server
	port                int
	host                string

	// Database
	db_host             string
	db_port             int
	db_user             string
	db_password         string
	db_name             string

	// JWT
	jwt_secret          string
	jwt_expiry_hours    int

	// Auth
	auth_debug          bool
	max_login_attempts  int
	lockout_duration_min int

	// CORS
	cors_origins        []string

	// Logging
	log_level           string
}

// get_app_config retourne la configuration de l'application
pub fn get_app_config() AppConfig {
	env_str := os.getenv_opt('ENV') or { 'development' }
	log.debug('Variables Env: ${env_str}')
	env := parse_environment(env_str)

	// Valider les variables critiques en production
	if env == .production {
		validate_production_env()
	}

	return AppConfig{
		// Environment
		env:              env
		is_production:    env == .production
		is_development:   env == .development

		// Server
		port:             get_int_env('PORT', 8080)
		host:             os.getenv_opt('HOST') or { '0.0.0.0' }

		// Database
		db_host:          os.getenv_opt('DB_HOST') or { 'localhost' }
		db_port:          get_int_env('DB_PORT', 5432)
		db_user:          os.getenv_opt('DB_USER') or { 'yaday' }
		db_password:      os.getenv_opt('DB_PASSWORD') or { 'Yaday#1991' }
		db_name:          os.getenv_opt('DB_NAME') or { 'assetsmanagement' }

		// JWT
		jwt_secret:       get_jwt_secret(env)
		jwt_expiry_hours: get_int_env('JWT_EXPIRY_HOURS', 24)

		// Auth
		auth_debug:       get_bool_env('AUTH_DEBUG', false)
		max_login_attempts:     get_int_env('MAX_LOGIN_ATTEMPTS', 5)
		lockout_duration_min:   get_int_env('LOCKOUT_DURATION_MIN', 15)

		// CORS
		cors_origins:     get_cors_origins()

		// Logging
		log_level:        os.getenv_opt('LOG_LEVEL') or { 'info' }
	}
}

// parse_environment convertit une string en enum Environment
fn parse_environment(env_str string) Environment {
	return match env_str.to_lower() {
		'production' { Environment.production }
		'staging' { Environment.staging }
		else { Environment.development }
	}
}

// get_jwt_secret retourne la clé JWT de manière sécurisée
fn get_jwt_secret(env Environment) string {
	secret := os.getenv_opt('JWT_SECRET') or { '' }

	// En production, la clé est obligatoire
	if env == .production {
		if secret.len == 0 {
			log.error('FATAL: JWT_SECRET environment variable is required in production')
			panic('JWT_SECRET is required in production')
		}
		if secret.len < 32 {
			log.warn('WARNING: JWT_SECRET should be at least 32 characters for security')
		}
		return secret
	}

	// En development/staging, utiliser une clé par défaut stable
	if secret.len > 0 {
		return secret
	}

	log.warn('Using default JWT_SECRET for development. Never use in production!')
	return 'dev-secret-key-change-in-production-please-12345'
}

// get_int_env récupère une variable d'environnement entière avec valeur par défaut
fn get_int_env(key string, default_value int) int {
	value := os.getenv_opt(key) or { return default_value }
	parsed := value.int()
	if parsed == 0 && value != '0' {
		log.warn('Invalid integer value for ${key}, using default: ${default_value}')
		return default_value
	}
	return parsed
}

// get_bool_env récupère une variable d'environnement booléenne
fn get_bool_env(key string, default_value bool) bool {
	value := os.getenv_opt(key) or { return default_value }
	return value.to_lower() in ['1', 'true', 'yes', 'on']
}

// get_cors_origins retourne la liste des origines CORS autorisées
fn get_cors_origins() []string {
	origins_str := os.getenv_opt('CORS_ORIGINS') or { 'http://localhost:4200,http://localhost:3000' }

	// Split par virgule et trim les espaces
	origins := origins_str.split(',').map(it.trim_space())

	return origins
}

// validate_production_env valide que toutes les variables critiques sont définies
fn validate_production_env() {
	required_vars := ['JWT_SECRET', 'DB_HOST', 'DB_USER', 'DB_PASSWORD', 'DB_NAME']

	mut missing := []string{}
	for var_name in required_vars {
		if os.getenv_opt(var_name) or { '' }.len == 0 {
			missing << var_name
		}
	}

	if missing.len > 0 {
		error_msg := 'Missing required environment variables in production: ${missing.join(", ")}'
		log.error(error_msg)
		panic(error_msg)
	}

	log.info('✅ Production environment variables validated successfully')
}

// log_config affiche la configuration de l'application (masquant les secrets)
pub fn log_config(config AppConfig) {
	log.info('=== Application Configuration ===')
	log.info('Environment: ${config.env}')
	log.info('Server: ${config.host}:${config.port}')
	log.info('Database: ${config.db_user}@${config.db_host}:${config.db_port}/${config.db_name}')
	log.info('JWT Expiry: ${config.jwt_expiry_hours} hours')
	log.info('CORS Origins: ${config.cors_origins.join(", ")}')
	log.info('Log Level: ${config.log_level}')
	if config.auth_debug {
		log.warn('⚠️ AUTH_DEBUG is enabled (development only!)')
	}
	log.info('==================================')
}
