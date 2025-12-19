module models

// import time

pub enum AssetStatus {
	available
	assigned
	maintenance
	retired
	lost
}

pub struct Asset {
pub mut:
	id                int @[primary; sql: serial]
	name              string
	serial_number     string
	category          string
	status            AssetStatus = .available
	tag_number        string
	purchase_date     string
	purchase_price    f64
	useful_life_years int
	location_id       int
	assigned_user_id  int
	image_url         string
	qr_code_data      string
}
