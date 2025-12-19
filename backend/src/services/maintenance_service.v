module services

import db.pg
import src.http.dto
import src.models
import log
import time

pub fn get_all_maintenance(mut db pg.DB) ![]models.Maintenance {
    maintenance := sql db {
        select from models.Maintenance order by scheduled_date desc
    } or {
        log.error('Error fetching all maintenance: ${err}')
        return error('DB error: ${err}')
    }

    return maintenance
}

pub fn get_maintenance_by_id(mut db pg.DB, id int) !models.Maintenance {
    id_param := id
    maintenance := sql db {
        select from models.Maintenance where id == id_param limit 1
    } or {
        return error('Maintenance not found')
    }

	maintenance_one := maintenance.first()
    return maintenance_one
}

pub fn get_upcoming_maintenance(mut db pg.DB, days int) ![]models.Maintenance {
    now := time.now()
    future_date := now.add(days * 24 * time.hour)
    
    log.info('Fetching upcoming maintenance from now=${now} to future_date=${future_date}')
    
    maintenance := sql db {
        select from models.Maintenance 
        where scheduled_date >= now && scheduled_date <= future_date
        && status != .completed && status != .cancelled
        order by scheduled_date
    } or {
        log.error('Error fetching upcoming maintenance: ${err}')
        return error('DB error: ${err}')
    }

    log.info('Found ${maintenance.len} upcoming maintenance records')
    return maintenance
}

pub fn create_maintenance(mut db pg.DB, req dto.CreateMaintenanceRequest) !models.Maintenance {
    // Validation de base
    if req.asset_id <= 0 {
        return error('Asset ID is required')
    }

    // Vérifier que l'asset existe
    asset_exists := sql db {
        select count from models.Asset where id == req.asset_id
    } or {
        return error('DB error checking asset: ${err}')
    }

    if asset_exists == 0 {
        return error('Asset not found')
    }

    // Parser le type de maintenance
    maintenance_type := match req.maintenance_type.to_lower() {
        'preventive' { models.MaintenanceType.preventive }
        'corrective' { models.MaintenanceType.corrective }
        'predictive' { models.MaintenanceType.predictive }
        'emergency' { models.MaintenanceType.emergency }
        else { models.MaintenanceType.preventive }
    }

    // Parser les dates
    scheduled_date := time.parse(req.scheduled_date) or {
        return error('Invalid scheduled_date format. Use RFC3339 format.')
    }

    completed_date := if req.completed_date != "" {
        time.parse(req.completed_date) or {
            return error('Invalid completed_date format. Use RFC3339 format.')
        }
    } else {
        none
    }

    maintenance := models.Maintenance{
        asset_id: req.asset_id
        maintenance_type: maintenance_type
        status: models.MaintenanceStatus.scheduled
        scheduled_date: scheduled_date
        completed_date: completed_date
        cost: req.cost or { 0.0 }
        notes: req.notes
    }

    sql db {
        insert maintenance into models.Maintenance
    } or {
        return error('DB error creating maintenance: ${err}')
    }

    return maintenance
}

pub fn update_maintenance(mut db pg.DB, id int, req dto.UpdateMaintenanceRequest) !models.Maintenance {
    mut maintenance := get_maintenance_by_id(mut db, id)!
    id_param := id

    // Mettre à jour les champs fournis
    if req.maintenance_type != "" {
        maintenance.maintenance_type = match req.maintenance_type.to_lower() {
            'preventive' { models.MaintenanceType.preventive }
            'corrective' { models.MaintenanceType.corrective }
            'predictive' { models.MaintenanceType.predictive }
            'emergency' { models.MaintenanceType.emergency }
            else { maintenance.maintenance_type }
        }
    }
    
    if req.status != "" {
        old_status := maintenance.status
        maintenance.status = match req.status.to_lower() {
            'scheduled' { models.MaintenanceStatus.scheduled }
            'in_progress' { models.MaintenanceStatus.in_progress }
            'completed' { models.MaintenanceStatus.completed }
            'overdue' { models.MaintenanceStatus.overdue }
            'cancelled' { models.MaintenanceStatus.cancelled }
            else { maintenance.status }
        }

        // Si le statut passe à "completed", définir la date de complétion automatiquement
        if old_status != .completed && maintenance.status == .completed {
            maintenance.completed_date = time.now()
        }
    }
    
    if req.scheduled_date != "" {
        maintenance.scheduled_date = time.parse(req.scheduled_date) or {
            return error('Invalid scheduled_date format. Use RFC3339 format.')
        }
    }
    
    if req.completed_date != "" {
        maintenance.completed_date = time.parse(req.completed_date) or {
            return error('Invalid completed_date format. Use RFC3339 format.')
        }
    }
    
    if req.cost > 0 {
        maintenance.cost = req.cost
    }
    
    if req.notes != "" {
        maintenance.notes = req.notes
    }

    sql db {
        update models.Maintenance 
        set asset_id=maintenance.asset_id, 
            maintenance_type=maintenance.maintenance_type, 
            status=maintenance.status, 
            scheduled_date=maintenance.scheduled_date, 
            completed_date=maintenance.completed_date, 
            cost=maintenance.cost, 
            notes=maintenance.notes
        where id == id_param
    } or {
        return error('DB error updating maintenance: ${err}')
    }

    return maintenance
}

pub fn delete_maintenance(mut db pg.DB, id int) !bool {
    id_param := id

    sql db {
        delete from models.Maintenance where id == id_param
    } or {
        return error('DB error: ${err}')
    }

    return true
}

pub fn check_overdue_maintenance(mut db pg.DB) !int {
    now := time.now()
    
    // Mettre à jour les maintenances en retard
    sql db {
        update models.Maintenance 
        set status = .overdue
        where scheduled_date < now && status == .scheduled
    } or {
        log.error('Error updating overdue maintenance: ${err}')
        return error('DB error: ${err}')
    }

    // Compter les maintenances en retard
    overdue_count := sql db {
        select count from models.Maintenance where status == .overdue
    } or {
        return error('DB error counting overdue maintenance: ${err}')
    }

    return overdue_count
}

pub fn get_maintenance_by_asset(mut db pg.DB, asset_id int) ![]models.Maintenance {
    asset_param := asset_id
    
    maintenance := sql db {
        select from models.Maintenance 
        where asset_id == asset_param 
        order by scheduled_date desc
    } or {
        return error('DB error: ${err}')
    }

    return maintenance
}

pub fn get_maintenance_stats(mut db pg.DB) !models.MaintenanceStats {
    now := time.now()
    week_from_now := now.add(7 * 24 * time.hour)

    // Compter par statut
    total_maintenance := sql db {
        select count from models.Maintenance
    } or { 0 }

    scheduled_count := sql db {
        select count from models.Maintenance where status == .scheduled
    } or { 0 }

    in_progress_count := sql db {
        select count from models.Maintenance where status == .in_progress
    } or { 0 }

    completed_count := sql db {
        select count from models.Maintenance where status == .completed
    } or { 0 }

    overdue_count := sql db {
        select count from models.Maintenance where status == .overdue
    } or { 0 }

    upcoming_count := sql db {
        select count from models.Maintenance 
        where scheduled_date >= now && scheduled_date <= week_from_now
        && status != .completed && status != .cancelled
    } or { 0 }

    // Coûts - simplifié
    mut total_cost := 0.0
    completed_maintenance := sql db {
        select from models.Maintenance where status == .completed
    } or { []models.Maintenance{} }
    
    for maint in completed_maintenance {
        total_cost += maint.cost
    }

    average_cost := if completed_count > 0 { total_cost / f64(completed_count) } else { 0.0 }

    // Type le plus commun - simplifié
    all_maintenance := sql db {
        select from models.Maintenance
    } or { []models.Maintenance{} }
    
    mut type_counts := map[string]int{}
    mut most_common_type := 'preventive'
    mut max_count := 0
    
    for maint in all_maintenance {
        type_str := match maint.maintenance_type {
            .preventive { 'preventive' }
            .corrective { 'corrective' }
            .predictive { 'predictive' }
            .emergency { 'emergency' }
        }
        type_counts[type_str] = type_counts[type_str] + 1
        if type_counts[type_str] > max_count {
            max_count = type_counts[type_str]
            most_common_type = type_str
        }
    }

    return models.MaintenanceStats{
        total_maintenance: total_maintenance
        scheduled_count: scheduled_count
        in_progress_count: in_progress_count
        completed_count: completed_count
        overdue_count: overdue_count
        upcoming_count: upcoming_count
        total_cost: total_cost
        average_cost: average_cost
        most_common_type: most_common_type
    }
}
