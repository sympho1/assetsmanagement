module config

import db.pg
import os

pub struct DBConfig {
pub:
	host     string
	port     int
	user     string
	password string
	dbname   string
}

pub fn get_db_connection() !pg.DB {
	config := DBConfig{
		host:     os.getenv_opt('DB_HOST') or { 'localhost' }
		port:     os.getenv_opt('DB_PORT') or { '5432' }.int()
		user:     os.getenv_opt('DB_USER') or { 'yaday' }
		password: os.getenv_opt('DB_PASSWORD') or { 'Yaday#1991' }
		dbname:   os.getenv_opt('DB_NAME') or { 'assets_db' }
	}
	dump(config)

	return pg.connect(
		host:     config.host
		port:     config.port
		user:     config.user
		password: config.password
		dbname:   config.dbname
	)!
}
