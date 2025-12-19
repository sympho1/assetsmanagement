
module dto

// import time



pub struct CreateAssetRequest {
pub:
	name              string
	serial_number     string
	category          string
	status            ?string  // available, assigned, maintenance, retired, lost
	purchase_date     ?string
	purchase_price    ?f64
	useful_life_years ?int
	location_id       ?int
	assigned_user_id  ?int
	image_url         ?string
}

pub struct UpdateAssetRequest {
pub:
	name              ?string
	category          ?string
	status            ?string
	purchase_date     ?string
	purchase_price    ?f64
	useful_life_years ?int
	location_id       ?int
}

pub struct AssetResponse {
pub:
	id                int
	name              string
	serial_number     string
	category          string
	status            string
	tag_number        string
	purchase_date     ?string
	purchase_price    ?f64
	location_id       ?int
	assigned_user_id  int
	qr_code_data	  string
}
