module models

pub struct MaintenanceStats {
pub:
    total_maintenance      int
    scheduled_count        int
    in_progress_count      int
    completed_count        int
    overdue_count          int
    upcoming_count         int // Prochains 7 jours
    total_cost             f64
    average_cost           f64
    most_common_type       string
}