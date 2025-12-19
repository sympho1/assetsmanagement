module models

// Modèle de localisation (emplacement)

pub enum LocationType {
    office
    warehouse
    production_site
    remote_site
}

pub struct Location {
pub mut:
    id            int          @[primary; sql: serial]
    name          string       @[required]
    location_type LocationType @[required]
    address       string
    contact_info  string
    is_active     bool @[default: true]
}
