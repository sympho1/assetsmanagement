module services

import db.pg
import time
import src.models
import src.http.dto
import log

// Récupère une liste paginée d'assets
pub fn get_all_assets(mut db pg.DB, page int, page_size int) ![]models.Asset {
	limit := if page_size <= 0 { 10 } else { page_size }
	p := if page <= 0 { 1 } else { page }
	offset := (p - 1) * limit

	log.info('request to fetch all assets')

	assets := sql db {
		select from models.Asset limit limit offset offset
	} or {
		log.error('Error: while fetching all assets: ${err}')
		return error('DB error: ${err}')
	}

	return assets
}

// Récupère un asset par son id
pub fn get_asset_by_id(mut db pg.DB, id int) !models.Asset {
	id_param := id
	asset := sql db {
		select from models.Asset where id == id_param limit 1
	} or {
		log.error('DB error: ${err}')
		return error('DB error: ${err}')
	}

	if asset.len == 0 {
		return error('Not found')
	}

	return asset.first()
}

// Crée un asset à partir d'un DTO
pub fn create_asset(mut db pg.DB, req dto.CreateAssetRequest) !models.Asset {
	// Générer un tag simple AST-<timestamp>
	ts := time.now().unix()
	tag := 'AST-${ts}'

	// Générer les données du QR code
	qr_data := 'Asset: ${tag}\nName: ${req.name}\nSerial: ${req.serial_number}' //  or { '' }

	// Mapper le statut string vers l'enum, défaut: available
	mut status := models.AssetStatus.available
	if s := req.status {
		status = match s.to_lower() {
			'available' { .available }
			'assigned' { .assigned }
			'maintenance' { .maintenance }
			'retired' { .retired }
			'lost' { .lost }
			else { .available }
		}
	}

	// Mapper DTO -> modèle (valeurs par défaut pour les champs optionnels)
	mut asset := models.Asset{
		name:              req.name
		serial_number:     req.serial_number
		category:          req.category
		status:            status
		tag_number:        tag
		purchase_date:     req.purchase_date or { '1970-01-01 00:00:00' }
		purchase_price:    req.purchase_price or { 0.0 }
		useful_life_years: req.useful_life_years or { 0 }
		location_id:       req.location_id or { 0 }
		assigned_user_id:  req.assigned_user_id or { 0 }
		image_url:         req.image_url or { '' }
		qr_code_data:      qr_data
	}

	sql db {
		insert asset into models.Asset
	} or {
		error_msg := err.msg()
		if error_msg.contains('duplicate key') || error_msg.contains('serial_number') {
			return error('Serial number already exists')
		}
		return error('DB error: ${err}')
	}

	// Récupérer l'asset inséré (id rempli par l'ORM si supporté, sinon reselect)
	if asset.id == 0 {
		// fallback: retrouver par tag unique
		tag_param := tag
		assets := sql db {
			select from models.Asset where tag_number == tag_param limit 1
		} or { return error('DB error after insert: ${err}') }

		asset = assets.first()
	}

	return asset
}

// Met à jour un asset
pub fn update_asset(mut db pg.DB, id int, req dto.UpdateAssetRequest) !models.Asset {
	// Vérifier si l'asset existe
	mut asset := get_asset_by_id(mut db, id) or { return error('Not found') }

	// Mise à jour des champs si présents
	if val := req.name {
		asset.name = val
	}
	if val := req.category {
		asset.category = val
	}
	if val := req.purchase_date {
		asset.purchase_date = val
	}
	if val := req.purchase_price {
		asset.purchase_price = val
	}
	if val := req.useful_life_years {
		asset.useful_life_years = val
	}
	if val := req.location_id {
		asset.location_id = val
	}

	if s := req.status {
		asset.status = match s.to_lower() {
			'available' { models.AssetStatus.available }
			'assigned' { models.AssetStatus.assigned }
			'maintenance' { models.AssetStatus.maintenance }
			'retired' { models.AssetStatus.retired }
			'lost' { models.AssetStatus.lost }
			else { asset.status }
		}
	}

	sql db {
		update models.Asset set name = asset.name, category = asset.category, status = asset.status,
		purchase_date = asset.purchase_date, purchase_price = asset.purchase_price, useful_life_years = asset.useful_life_years,
		location_id = asset.location_id where id == id
	} or { return error('DB error: ${err}') }

	return asset
}

// Supprime un asset
pub fn delete_asset(mut db pg.DB, id int) ! {
	// Vérifier l'existence
	get_asset_by_id(mut db, id) or { return error('Not found') }

	sql db {
		delete from models.Asset where id == id
	} or { return error('DB error: ${err}') }
}
