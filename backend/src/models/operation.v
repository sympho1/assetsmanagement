module models

import time

// Transfers
pub enum TransferStatus {
	pending
	approved
	completed
	rejected
}

pub struct Transfer {
pub mut:
	id               int @[primary; sql: serial]
	asset_id         int @[required]
	from_location_id int @[required]
	to_location_id   int @[required]
	requested_by     int @[required] // User ID
	approved_by      int // User ID, nullable
	status           TransferStatus @[required]
	request_date     time.Time      @[sql: 'DEFAULT now()']
	completion_date  time.Time
}

// Inventories
pub enum InventoryStatus {
	planned
	in_progress
	completed
	partial
}

pub struct Inventory {
pub mut:
	id             int @[primary; sql: serial]
	location_id    int @[required]
	scheduled_date time.Time
	status         InventoryStatus @[required]
	auditor_id     int             @[required] // User ID
}

pub enum InventoryItemStatus {
	present
	missing
	damaged
}

pub struct InventoryItem {
pub mut:
	id           int                 @[primary; sql: serial]
	inventory_id int                 @[required]
	asset_id     int                 @[required]
	status       InventoryItemStatus @[required]
	checked_at   time.Time           @[sql: 'DEFAULT now()']
}
