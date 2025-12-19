module controllers

import db.pg
import src.services
import src.http.dto
import src.http.responses as _
import src.models
import log

pub fn get_maintenance_list(mut db pg.DB) ![]dto.MaintenanceResponse {
	// Vérifier d'abord les maintenances en retard
	services.check_overdue_maintenance(mut db) or {
		log.error('Warning: Failed to check overdue maintenance: ${err}')
	}

	maintenance_records := services.get_all_maintenance(mut db) or { return error('Service error') }

	mut response := []dto.MaintenanceResponse{}

	for maintenance_record in maintenance_records {
		response << build_maintenance_response(mut db, maintenance_record)!
	}

	return response
}

pub fn get_upcoming_maintenance(mut db pg.DB, days int) ![]dto.MaintenanceResponse {
	maintenance_records := services.get_upcoming_maintenance(mut db, days) or {
		return error('Service error')
	}

	mut response := []dto.MaintenanceResponse{}

	for maintenance_record in maintenance_records {
		response << build_maintenance_response(mut db, maintenance_record)!
	}

	return response
}

pub fn get_maintenance_by_id_response(mut db pg.DB, id int) !dto.MaintenanceResponse {
	maintenance := services.get_maintenance_by_id(mut db, id) or {
		return error('Maintenance not found')
	}

	return build_maintenance_response(mut db, maintenance)!
}

pub fn create_maintenance_from_request(mut db pg.DB, req dto.CreateMaintenanceRequest) !dto.MaintenanceResponse {
	maintenance := services.create_maintenance(mut db, req) or { return error(err.msg()) }

	return build_maintenance_response(mut db, maintenance)!
}

pub fn update_maintenance_from_request(mut db pg.DB, id int, req dto.UpdateMaintenanceRequest) !dto.MaintenanceResponse {
	maintenance := services.update_maintenance(mut db, id, req) or {
		return error(err.msg())
	}

	return build_maintenance_response(mut db, maintenance)!
}

pub fn delete_maintenance_by_id(mut db pg.DB, id int) ! {
	services.delete_maintenance(mut db, id) or { return error(err.msg()) }
}

// Fonction helper pour construire la réponse maintenance
fn build_maintenance_response(mut db pg.DB, maintenance models.Maintenance) !dto.MaintenanceResponse {
	// Récupérer le nom de l'asset
	asset_id_param := maintenance.asset_id
	assets := sql db {
		select from models.Asset where id == asset_id_param limit 1
	} or { []models.Asset{} }

	asset_name := if assets.len > 0 {
		assets[0].name
	} else {
		'Unknown Asset'
	}

	return dto.MaintenanceResponse{
		id:               maintenance.id
		asset_id:         maintenance.asset_id
		asset_name:       asset_name
		maintenance_type: match maintenance.maintenance_type {
			.preventive { 'preventive' }
			.corrective { 'corrective' }
			.predictive { 'predictive' }
			.emergency { 'emergency' }
		}
		status:           match maintenance.status {
			.scheduled { 'scheduled' }
			.in_progress { 'in_progress' }
			.completed { 'completed' }
			.overdue { 'overdue' }
			.cancelled { 'cancelled' }
		}
		scheduled_date:   maintenance.scheduled_date.format()
		completed_date:   if maintenance.completed_date != none {
			maintenance.completed_date.format()
		} else {
			none
		}
		cost:             maintenance.cost
		notes:            maintenance.notes
	}
}

pub fn get_maintenance_stats(mut db pg.DB) !models.MaintenanceStats {
	return services.get_maintenance_stats(mut db)!
}

pub fn get_maintenance_by_asset(mut db pg.DB, asset_id int) ![]dto.MaintenanceResponse {
	maintenance_records := services.get_maintenance_by_asset(mut db, asset_id) or {
		return error('Service error')
	}

	mut response := []dto.MaintenanceResponse{}

	for maintenance_record in maintenance_records {
		response << build_maintenance_response(mut db, maintenance_record)!
	}

	return response
}
