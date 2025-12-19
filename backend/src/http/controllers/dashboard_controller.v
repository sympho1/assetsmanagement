module controllers

import db.pg
import src.services
import src.http.dto

pub fn get_dashboard_stats_response(mut db pg.DB) !dto.DashboardStatsResponse {
	stats := services.get_dashboard_stats(mut db) or { return error('Service error: ${err}') }
	return stats
}
