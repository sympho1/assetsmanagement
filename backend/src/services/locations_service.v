module services

import db.pg
import src.models
import src.http.dto
import log

pub fn get_all_locations(mut db pg.DB) ![]models.Location {
    log.info('Fetching all locations')

    locations := sql db {
        select from models.Location order by name
    } or {
        log.error('Error fetching all locations: ${err}')
        return error('DB error: ${err}')
    }

    return locations
}

pub fn get_active_locations(mut db pg.DB) ![]models.Location {
    locations := sql db {
        select from models.Location where is_active == true order by name
    } or {
        log.error('Error fetching active locations: ${err}')
        return error('DB error: ${err}')
    }

    return locations
}

pub fn get_locations_by_type(mut db pg.DB, location_type string) ![]models.Location {
    type_param := location_type
    
    // Récupérer toutes les locations et filtrer en V
    all_locations := sql db {
        select from models.Location order by name
    } or {
        log.error('Error fetching locations by type: ${err}')
        return error('DB error: ${err}')
    }

    mut locations := []models.Location{}
    for loc in all_locations {
        loc_type_str := match loc.location_type {
            .office { 'office' }
            .warehouse { 'warehouse' }
            .production_site { 'production_site' }
            .remote_site { 'remote_site' }
        }
        if loc_type_str.to_lower() == type_param.to_lower() {
            locations << loc
        }
    }

    return locations
}

pub fn get_location_by_id(mut db pg.DB, id int) !models.Location {
    id_param := id
    location := sql db {
        select from models.Location where id == id_param limit 1
    } or {
        log.error('DB error: ${err}')
        return error('DB error: ${err}')
    }

    if location.len == 0 {
        return error('Not found')
    }

    return location.first()
}

pub fn create_location(mut db pg.DB, req dto.CreateLocationRequest) !models.Location {
    // Validation
    trimmed_name := req.name
    if trimmed_name.len == 0 {
        return error('Location name is required')
    }

    // Vérifier si le nom existe déjà
    name_param := trimmed_name
    existing := sql db {
        select count from models.Location where name == name_param
    } or {
        return error('DB error checking location name: ${err}')
    }

    if existing > 0 {
        return error('Location name already exists')
    }

    // Mapper le type de localisation string vers l'enum
    location_type := match req.location_type.to_lower() {
        'office' { models.LocationType.office }
        'warehouse' { models.LocationType.warehouse }
        'production_site' { models.LocationType.production_site }
        'remote_site' { models.LocationType.remote_site }
        else { 
            log.warn('Unknown location type: ${req.location_type}, defaulting to office')
            models.LocationType.office 
        }
    }

    location := models.Location{
        name: trimmed_name
        location_type: location_type
        address: req.address
        contact_info: req.contact_info
        is_active: req.is_active or { true }
    }

    sql db {
        insert location into models.Location
    } or {
        error_msg := err.msg()
        if error_msg.contains('duplicate key') || error_msg.contains('unique') {
            return error('Location name already exists')
        }
        log.error('Error creating location: ${err}')
        return error('DB error: ${err}')
    }

    log.info('Created location: ${location.name} (ID: ${location.id})')
    return location
}

pub fn update_location(mut db pg.DB, id int, req dto.UpdateLocationRequest) !models.Location {
    mut location := get_location_by_id(mut db, id)!
    id_param := id

    // Vérifier si le nouveau nom existe déjà (si on change le nom)
    if req.name != "" {
        trimmed_name := req.name
        if trimmed_name != location.name {
            name_param := trimmed_name
            existing := sql db {
                select count from models.Location where name == name_param && id != id_param
            } or {
                return error('DB error checking location name: ${err}')
            }

            if existing > 0 {
                return error('Location name already exists')
            }
            location.name = trimmed_name
        }
    }

    if req.location_type != "" {
        location.location_type = match req.location_type.to_lower() {
            'office' { models.LocationType.office }
            'warehouse' { models.LocationType.warehouse }
            'production_site' { models.LocationType.production_site }
            'remote_site' { models.LocationType.remote_site }
            else { 
                log.warn('Unknown location type: ${req.location_type}, keeping current type')
                location.location_type 
            }
        }
    }
    
    if req.address != "" {
        location.address = req.address
    }
    
    if req.contact_info != "" {
        location.contact_info = req.contact_info
    }
    
    // Pour is_active, on considère qu'il est toujours fourni dans une update
    location.is_active = req.is_active

    sql db {
        update models.Location 
        set name=location.name, 
            location_type=location.location_type, 
            address=location.address, 
            contact_info=location.contact_info, 
            is_active=location.is_active 
        where id == id_param
    } or {
        log.error('Error updating location: ${err}')
        return error('DB error: ${err}')
    }

    log.info('Updated location: ${location.name} (ID: ${location.id})')
    return location
}

pub fn delete_location(mut db pg.DB, id int) !bool {
    location := get_location_by_id(mut db, id)!
    id_param := id

    // Vérifier si des assets sont associés à cette localisation
    asset_count := sql db {
        select count from models.Asset where location_id == id_param
    } or {
        return error('DB error checking associated assets: ${err}')
    }

    if asset_count > 0 {
        return error('Cannot delete location with ${asset_count} associated assets. Please reassign or delete the assets first.')
    }

    sql db {
        delete from models.Location where id == id_param
    } or {
        log.error('Error deleting location: ${err}')
        return error('DB error: ${err}')
    }

    log.info('Deleted location: ${location.name} (ID: ${id})')
    return true
}

pub fn get_location_stats(mut db pg.DB, location_id int) !models.LocationStats {
    location := get_location_by_id(mut db, location_id)!
    id_param := location_id

    // Compter les assets par statut
    total_assets := sql db {
        select count from models.Asset where location_id == id_param
    } or { 0 }

    active_assets := sql db {
        select count from models.Asset where location_id == id_param && status == .available
    } or { 0 }

    maintenance_assets := sql db {
        select count from models.Asset where location_id == id_param && status == .maintenance
    } or { 0 }

    available_assets := sql db {
        select count from models.Asset where location_id == id_param && status == .available
    } or { 0 }

    return models.LocationStats{
        id: location.id
        name: location.name
        location_type: location.location_type.str()
        total_assets: total_assets
        active_assets: active_assets
        maintenance_assets: maintenance_assets
        available_assets: available_assets
    }
}

pub fn get_all_locations_stats(mut db pg.DB) ![]models.LocationStats {
    locations := get_all_locations(mut db)!
    mut stats := []models.LocationStats{}

    for location in locations {
        stat := get_location_stats(mut db, location.id)!
        stats << stat
    }

    return stats
}