module controllers

import db.pg
import src.services
import src.http.dto
import src.http.responses as _
import src.models
import log
// import time

// Helpers : pas d'accès direct à ctx, juste logique métier
pub fn get_assets_list(mut db pg.DB, page int, page_size int) !([]dto.AssetResponse, int) {
	// Appeler le service
	assets := services.get_all_assets(mut db, page, page_size) or { return error('Service error') }

	// Compter le total d'assets
	total_query := sql db {
		select count from models.Asset
	} or { return error('Error counting assets') }
	total := total_query //.first().int()

	// Mapper vers DTO
	response := assets.map(dto.AssetResponse{
		id:               it.id
		name:             it.name
		serial_number:    it.serial_number
		category:         it.category
		status:           match it.status {
			.available { 'available' }
			.assigned { 'assigned' }
			.maintenance { 'maintenance' }
			.retired { 'retired' }
			.lost { 'lost' }
		}
		tag_number:       it.tag_number
		purchase_date:    if it.purchase_date != '' { it.purchase_date } else { none }
		purchase_price:   it.purchase_price
		location_id:      it.location_id
		assigned_user_id: it.assigned_user_id
		qr_code_data:     it.qr_code_data
	})

	return response, total
}

pub fn get_asset_by_id_response(mut db pg.DB, id int) !dto.AssetResponse {
	asset := services.get_asset_by_id(mut db, id) or { return error('Asset not found') }

	return dto.AssetResponse{
		id:               asset.id
		name:             asset.name
		serial_number:    asset.serial_number
		category:         asset.category
		status:           asset.status.str()
		tag_number:       asset.tag_number
		purchase_date:    asset.purchase_date
		purchase_price:   asset.purchase_price
		location_id:      asset.location_id
		assigned_user_id: asset.assigned_user_id
		qr_code_data:     asset.qr_code_data
	}
}

pub fn create_asset_from_request(mut db pg.DB, req dto.CreateAssetRequest) !dto.AssetResponse {
	asset := services.create_asset(mut db, req) or {
		log.error('Erreur Controller: creation d\'asset echouée: ${err}')
		error_msg := err.msg()
		if error_msg.contains('already exists') {
			return error('DUPLICATE_SERIAL: ${error_msg}')
		}
		return error('CREATE_ERROR: ${error_msg}')
	}

	return dto.AssetResponse{
		id:               asset.id
		name:             asset.name
		serial_number:    asset.serial_number
		category:         asset.category
		status:           match asset.status {
			.available { 'available' }
			.assigned { 'assigned' }
			.maintenance { 'maintenance' }
			.retired { 'retired' }
			.lost { 'lost' }
		}
		tag_number:       asset.tag_number
		purchase_date:    asset.purchase_date
		purchase_price:   asset.purchase_price
		location_id:      asset.location_id
		assigned_user_id: asset.assigned_user_id
		qr_code_data:     asset.qr_code_data
	}
}

pub fn update_asset_from_request(mut db pg.DB, id int, req dto.UpdateAssetRequest) !dto.AssetResponse {
	asset := services.update_asset(mut db, id, req) or {
		log.error('Erreur Controller: update asset ${id}: ${err}')
		return err
	}

	return dto.AssetResponse{
		id:               asset.id
		name:             asset.name
		serial_number:    asset.serial_number
		category:         asset.category
		status:           match asset.status {
			.available { 'available' }
			.assigned { 'assigned' }
			.maintenance { 'maintenance' }
			.retired { 'retired' }
			.lost { 'lost' }
		}
		tag_number:       asset.tag_number
		purchase_date:    asset.purchase_date
		purchase_price:   asset.purchase_price
		location_id:      asset.location_id
		assigned_user_id: asset.assigned_user_id
		qr_code_data:     asset.qr_code_data
	}
}

pub fn delete_asset_by_id(mut db pg.DB, id int) ! {
	services.delete_asset(mut db, id) or {
		log.error('Erreur Controller: delete asset ${id}: ${err}')
		return err
	}
}
