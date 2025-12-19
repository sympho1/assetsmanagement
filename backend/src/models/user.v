module models

import time

pub enum UserRole {
	admin
	manager
	technician
	auditor
	user
}

pub struct User {
pub:
	id            int      @[primary; sql: serial]
	email         string   @[required; unique]
	password_hash string   @[required]
	role          UserRole @[required]
	matricule     string   @[unique]
	department    string
	phone         string
	created_at    time.Time @[sql: 'DEFAULT now()']
}
