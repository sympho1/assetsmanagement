module db

import db.pg
import src.models
import log

pub fn initialize_database(mut db pg.DB) ! {
	log.info('Initializing database tables...')

	sql db {
		create table models.Location
		create table models.Asset
		create table models.User
		create table models.Maintenance
		create table models.Transfer
		create table models.Inventory
		create table models.InventoryItem
	} or {
		// V ORM 'create table' returns error if table exists?
		// Actually, V ORM create table is usually safe/idempotent or we catch error.
		// But explicit error handling is good.
		// If it fails, we propagate error.
		return err
	}

	log.info('Database tables initialized successfully.')
}
