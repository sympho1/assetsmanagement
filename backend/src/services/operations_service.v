module services

import db.pg
import time
import src.models
import src.http.dto

// Liste paginée des opérations (MVP: on considère les maintenances comme opérations)
pub fn get_all_operations(mut db pg.DB, page int, page_size int) ![]models.Maintenance {
    limit := if page_size <= 0 { 10 } else { page_size }
    p := if page <= 0 { 1 } else { page }
    offset := (p - 1) * limit

    ops := sql db {
        select from models.Maintenance limit limit offset offset
    } or {
        return error('DB error: ${err}')
    }

    return ops
}

// Création d'une opération (MVP: Maintenance)
pub fn create_operation(mut db pg.DB, req dto.CreateOperationRequest) !models.Maintenance {
    maintenance_type := match req.maintenance_type.to_lower() {
        'preventive' { models.MaintenanceType.preventive }
        'corrective' { models.MaintenanceType.corrective }
        'predictive' { models.MaintenanceType.predictive }
        'emergency' { models.MaintenanceType.emergency }
        else { models.MaintenanceType.preventive }
    }

    mut op := models.Maintenance{
        asset_id: req.asset_id
        maintenance_type: maintenance_type
        status: models.MaintenanceStatus.scheduled
        scheduled_date: req.scheduled_date or { time.now() }
        completed_date: none
        cost: req.cost or { 0.0 }
        notes: req.notes or { '' }
    }

    sql db {
        insert op into models.Maintenance
    } or {
        return error('DB error: ${err}')
    }

    // If id not set, try to reselect (rare, but keeps parity with other services)
    if op.id == 0 {
        // Fallback: basic lookup by asset + type + scheduled_date
        aid := op.asset_id
        mtype := op.maintenance_type
        // V ORM equality on time.Time may vary; this is best-effort and safe if recent insert
        ops := sql db {
            select from models.Maintenance where asset_id == aid && maintenance_type == mtype order by id desc limit 1
        } or {
            return error('DB error after insert: ${err}')
        }
        op = ops.first()
    }

    return op
}
