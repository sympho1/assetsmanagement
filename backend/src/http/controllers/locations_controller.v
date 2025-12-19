module controllers

import db.pg
import src.services
import src.http.dto
import src.http.responses as _
import src.models
import log

pub fn get_locations_list(mut db pg.DB) ![]dto.LocationResponse {
    locations := services.get_all_locations(mut db) or {
        return error('Service error')
    }

    // Mapper vers DTO
    response := locations.map(dto.LocationResponse{
        id: it.id
        name: it.name
        location_type: match it.location_type {
            .office { 'office' }
            .warehouse { 'warehouse' }
            .production_site { 'production_site' }
            .remote_site { 'remote_site' }
        }
        address: it.address
        contact_info: it.contact_info
        is_active: it.is_active
    })

    return response
}

pub fn get_location_by_id_response(mut db pg.DB, id int) !dto.LocationResponse {
    location := services.get_location_by_id(mut db, id) or {
        return error('Location not found')
    }

    return dto.LocationResponse{
        id: location.id
        name: location.name
        location_type: match location.location_type {
            .office { 'office' }
            .warehouse { 'warehouse' }
            .production_site { 'production_site' }
            .remote_site { 'remote_site' }
        }
        address: location.address
        contact_info: location.contact_info
        is_active: location.is_active
    }
}

pub fn create_location_from_request(mut db pg.DB, req dto.CreateLocationRequest) !dto.LocationResponse {
    location := services.create_location(mut db, req) or {
        log.error('Erreur Controller: creation de location echouée: ${err}')
        error_msg := err.msg()
        if error_msg.contains('already exists') {
            return error('DUPLICATE_LOCATION: ${error_msg}')
        }
        return error('CREATE_ERROR: ${error_msg}')
    }

    return dto.LocationResponse{
        id: location.id
        name: location.name
        location_type: match location.location_type {
            .office { 'office' }
            .warehouse { 'warehouse' }
            .production_site { 'production_site' }
            .remote_site { 'remote_site' }
        }
        address: location.address
        contact_info: location.contact_info
        is_active: location.is_active
    }
}

pub fn update_location_from_request(mut db pg.DB, id int, req dto.UpdateLocationRequest) !dto.LocationResponse {
    location := services.update_location(mut db, id, req) or {
        log.error('Erreur Controller: mise à jour location echouée: ${err}')
        error_msg := err.msg()
        if error_msg.contains('not found') {
            return error('NOT_FOUND: ${error_msg}')
        }
        return error('UPDATE_ERROR: ${error_msg}')
    }

    return dto.LocationResponse{
        id: location.id
        name: location.name
        location_type: match location.location_type {
            .office { 'office' }
            .warehouse { 'warehouse' }
            .production_site { 'production_site' }
            .remote_site { 'remote_site' }
        }
        address: location.address
        contact_info: location.contact_info
        is_active: location.is_active
    }
}

pub fn delete_location_by_id(mut db pg.DB, id int) !bool {
    return services.delete_location(mut db, id) or {
        log.error('Erreur Controller: suppression location echouée: ${err}')
        error_msg := err.msg()
        if error_msg.contains('associated assets') {
            return error('CANNOT_DELETE: ${error_msg}')
        }
        return error('DELETE_ERROR: ${error_msg}')
    }
}

pub fn get_active_locations_list(mut db pg.DB) ![]dto.LocationResponse {
    locations := services.get_active_locations(mut db) or {
        return error('Service error')
    }

    return build_locations_response(locations)
}

pub fn get_locations_by_type(mut db pg.DB, location_type string) ![]dto.LocationResponse {
    locations := services.get_locations_by_type(mut db, location_type) or {
        return error('Service error')
    }

    return build_locations_response(locations)
}

pub fn get_location_stats(mut db pg.DB, location_id int) !models.LocationStats {
    return services.get_location_stats(mut db, location_id)!
}

pub fn get_all_locations_stats(mut db pg.DB) ![]models.LocationStats {
    return services.get_all_locations_stats(mut db)!
}

// Fonction helper pour construire la réponse locations
fn build_locations_response(locations []models.Location) []dto.LocationResponse {
    return locations.map(dto.LocationResponse{
        id: it.id
        name: it.name
        location_type: match it.location_type {
            .office { 'office' }
            .warehouse { 'warehouse' }
            .production_site { 'production_site' }
            .remote_site { 'remote_site' }
        }
        address: it.address
        contact_info: it.contact_info
        is_active: it.is_active
    })
}
