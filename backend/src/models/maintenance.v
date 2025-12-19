module models

import time

pub enum MaintenanceStatus {
    scheduled
    in_progress
    completed
    overdue
    cancelled
}

pub enum MaintenanceType {
    preventive
    corrective
    predictive
    emergency
}

pub struct Maintenance {
pub mut:
    id               int               @[primary; sql: serial]
    asset_id         int               @[required]
    maintenance_type MaintenanceType   @[required]
    status           MaintenanceStatus = .scheduled
    scheduled_date   time.Time         @[required]
    completed_date   ?time.Time
    cost             f64               @[default: 0.0]
    notes            string
}