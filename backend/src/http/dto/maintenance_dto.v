module dto

pub struct CreateMaintenanceRequest {
pub:
	asset_id         int
	maintenance_type string // preventive, corrective, predictive, emergency
	scheduled_date   string // RFC3339 format
	completed_date   string // RFC3339 format (optional)
	cost             ?f64
	notes            string
}

pub struct UpdateMaintenanceRequest {
pub:
	maintenance_type string // preventive, corrective, predictive, emergency
	status           string // scheduled, in_progress, completed, overdue, cancelled
	scheduled_date   string // RFC3339 format
	completed_date   string // RFC3339 format (optional)
	cost             f64
	notes            string
}

pub struct MaintenanceResponse {
pub:
	id               int
	asset_id         int
	asset_name       string
	maintenance_type string
	status           string
	scheduled_date   string
	completed_date   ?string
	cost             f64
	notes            string
}
