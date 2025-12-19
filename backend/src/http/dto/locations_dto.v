module dto

pub struct CreateLocationRequest {
pub:
    name          string
    location_type string // office, warehouse, production_site, remote_site
    address       string
    contact_info  string
    is_active     ?bool
}

pub struct UpdateLocationRequest {
pub:
    name          string
    location_type string
    address       string
    contact_info  string
    is_active     bool
}

pub struct LocationResponse {
pub:
    id           int
    name         string
    location_type string
    address      string
    contact_info string
    is_active    bool
}
