module services

import db.pg
import src.models
import src.http.dto
import log

pub fn get_dashboard_stats(mut db pg.DB) !dto.DashboardStatsResponse {
	log.info('get_dashboard_stats: fetching all assets...')

	// Fetch all assets
	assets := sql db {
		select from models.Asset
	} or {
		log.error('Error fetching all assets: ${err}')
		return error('DB error: ${err}')
	}

	log.info('get_dashboard_stats: found ${assets.len} assets')

	total_assets := assets.len
	mut maintenance_count := 0
	mut assigned_count := 0
	mut total_value := 0.0

	for asset in assets {
		total_value += asset.purchase_price
		if asset.status == .maintenance {
			maintenance_count++
		}
		if asset.status == .assigned {
			assigned_count++
		}
	}

	log.info('get_dashboard_stats: maintenance=${maintenance_count}, assigned=${assigned_count}, value=${total_value}')

	return dto.DashboardStatsResponse{
		total_assets:       total_assets
		total_value:        total_value
		assets_maintenance: maintenance_count
		assets_assigned:    assigned_count
	}
}
