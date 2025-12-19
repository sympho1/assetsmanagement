module models

pub struct LocationStats {
pub:
    id                int
    name              string
    location_type     string
    total_assets      int
    active_assets     int
    maintenance_assets int
    available_assets  int
}