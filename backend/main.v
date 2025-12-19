module main

import veb
import json
import log
import db.pg
import src.config
import src.db
import src.http.controllers
import src.http.middleware
import src.http.responses
import src.http.dto
import os

pub struct App {
	veb.Middleware[Context]
pub mut:
	db pg.DB
}

// Middleware d'authentification globall
fn auth_middleware(mut ctx Context) bool {
	eprintln('=== AUTH_MIDDLEWARE CALLED for URL: ${ctx.req.url} ===')
	if ctx.req.url == '/' || ctx.req.url == '/api/v1/health'
		|| ctx.req.url.starts_with('/api/v1/auth') {
		eprintln('=== SKIPPING AUTH for public endpoint ===')
		return true
	}

	auth_header := ctx.req.header.get(.authorization) or { '' }
	eprintln('=== AUTH HEADER: "${auth_header}" ===')

	user_id, role := middleware.check_auth(auth_header) or {
		eprintln('=== AUTH FAILED: ${err} ===')
		ctx.res.status_code = 401 //.unauthorized
		ctx.json({
			'error': {
				'code':       'UNAUTHORIZED'
				'message':    'Token invalide: ' + err.msg()
				'request_id': ''
			}
		}) // or {}
		return false
	}

	eprintln('=== AUTH SUCCESS: user_id=${user_id}, role=${role} ===')
	ctx.user_id = user_id
	ctx.role = role
	return true
}

pub struct Context {
	veb.Context
pub mut:
	user_id int
	role    string
}

// Middleware pour vérifier le token - cette méthode est appelée automatiquement par VEB
/*fn (mut ctx Context) before_request() veb.Result {
	eprintln('=== BEFORE_REQUEST CALLED for URL: ${ctx.req.url} ===')
	log.info('before_request called for URL: ${ctx.req.url}')
	if ctx.req.url == '/' || ctx.req.url == '/api/v1/health' || ctx.req.url.starts_with('/api/v1/auth') {
		log.info('Skipping auth for public endpoint: ${ctx.req.url}')
		return veb.no_result()
	}

	auth_header := ctx.req.header.get(.authorization) or { '' }
	eprintln('=== AUTH HEADER: "${auth_header}" ===')
	user_id, role := middleware.check_auth(auth_header) or {
		eprintln('=== AUTH ERROR: ${err} ===')
		// Mode debug: afficher la raison exacte de l'échec d'authentification
		debug := os.getenv_opt('AUTH_DEBUG') or { '' }
		if debug.to_lower() in ['1', 'true', 'yes', 'on'] {
			return ctx.json({'error': {'code': 'UNAUTHORIZED', 'message': 'Token invalide: ' + err.msg(), 'request_id': ''}})
		} else {
			return ctx.json({'error': {'code': 'UNAUTHORIZED', 'message': 'Token invalide', 'request_id': ''}})
		}
	}

	eprintln('=== AUTH SUCCESS: user_id=${user_id}, role=${role} ===')
	ctx.user_id = user_id
	ctx.role = role
	return veb.no_result()
}
*/
fn main() {
	load_env()

	db_conn := config.get_db_connection() or { panic(err) }

	mut app := &App{
		db: db_conn
	}

	defer {
		db_conn.close() or {}
	}

	db.initialize_database(mut app.db) or { panic(err) }

	// Enregistrer le middleware globalement
	eprintln('=== REGISTERING AUTH MIDDLEWARE ===')
	app.use(handler: auth_middleware)

	port := os.getenv_opt('PORT') or { '8080' }
	log.info('Server running on port ${port}')

	veb.run[App, Context](mut app, port.int())
}

// Routes
@['/']
pub fn (mut app App) home(mut ctx Context) veb.Result {
	return ctx.text('Assets Management API')
}

@['/api/v1/health']
pub fn (mut app App) health(mut ctx Context) veb.Result {
	return ctx.json({
		'status': 'ok'
	})
}

// ============ DASHBOARD ============
@['/api/v1/dashboard/stats'; 'get']
pub fn (mut app App) dashboard_stats(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	stats := controllers.get_dashboard_stats_response(mut app.db) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service: ' +
			err.msg(), .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, stats)
}

// ============ ASSETS ============
@['/api/v1/assets'; 'get']
pub fn (mut app App) list_assets(mut ctx Context) veb.Result {
	eprintln('=== LIST_ASSETS CALLED ===')

	// Vérification directe de l'authentification
	auth_header := ctx.req.header.get(.authorization) or { '' }
	eprintln('=== AUTH HEADER: "${auth_header}" ===')

	if auth_header == '' {
		eprintln('=== NO AUTH HEADER ===')
		return ctx.json({
			'error': {
				'code':       'UNAUTHORIZED'
				'message':    'Token manquant'
				'request_id': ''
			}
		})
	}

	if !auth_header.starts_with('Bearer ') {
		eprintln('=== INVALID AUTH FORMAT ===')
		return ctx.json({
			'error': {
				'code':       'UNAUTHORIZED'
				'message':    'Format invalide'
				'request_id': ''
			}
		})
	}

	token := auth_header.after('Bearer ').trim_space()
	eprintln('=== TOKEN: "${token}" ===')

	user_id, role := middleware.check_auth(auth_header) or {
		eprintln('=== AUTH FAILED: ${err} ===')
		return ctx.json({
			'error': {
				'code':       'UNAUTHORIZED'
				'message':    'Token invalide: ' + err.msg()
				'request_id': ''
			}
		})
	}

	eprintln('=== AUTH SUCCESS: user_id=${user_id}, role=${role} ===')
	ctx.user_id = user_id
	ctx.role = role

	// Vérification du rôle admin pour la liste
	if role.to_lower() != 'admin' {
		return ctx.json({
			'error': {
				'code':       'FORBIDDEN'
				'message':    'Accès refusé'
				'request_id': ''
			}
		})
	}

	page := (ctx.query['page'] or { '1' }).int()
	page_size := (ctx.query['pageSize'] or { '10' }).int()

	assets, total := controllers.get_assets_list(mut app.db, page, page_size) or {
		return ctx.json({
			'error': {
				'code':       'SERVICE_ERROR'
				'message':    'Erreur service'
				'request_id': ''
			}
		})
	}

	return responses.respond_list(mut ctx.Context, assets, page, page_size, total)
}

@['/api/v1/assets/:id'; 'get']
pub fn (mut app App) get_asset(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	asset := controllers.get_asset_by_id_response(mut app.db, id) or {
		return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Asset non trouvé',
			.not_found, '')
	}

	return responses.respond_ok(mut ctx.Context, asset)
}

@['/api/v1/assets'; 'post']
pub fn (mut app App) create_asset(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Autorisation: seul un administrateur peut créer un asset
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Seul un administrateur peut ajouter un asset',
			.forbidden, '')
	}

	req := json.decode(dto.CreateAssetRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	asset := controllers.create_asset_from_request(mut app.db, req) or {
		error_msg := err.msg()
		if error_msg.contains('DUPLICATE_SERIAL') {
			return responses.respond_error(mut ctx.Context, 'DUPLICATE_SERIAL', 'Ce numéro de série existe déjà',
				.conflict, '')
		}
		return responses.respond_error(mut ctx.Context, 'CREATE_ERROR', 'Erreur création: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, asset)
}

@['/api/v1/assets/:id'; 'put']
pub fn (mut app App) update_asset(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Autorisation: seul un administrateur peut modifier un asset
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Seul un administrateur peut modifier un asset',
			.forbidden, '')
	}

	req := json.decode(dto.UpdateAssetRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	asset := controllers.update_asset_from_request(mut app.db, id, req) or {
		error_msg := err.msg()
		if error_msg.contains('NOT_FOUND') {
			return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Asset non trouvé',
				.not_found, '')
		}
		if error_msg.contains('DUPLICATE_SERIAL') {
			return responses.respond_error(mut ctx.Context, 'DUPLICATE_SERIAL', 'Ce numéro de série existe déjà',
				.conflict, '')
		}
		return responses.respond_error(mut ctx.Context, 'UPDATE_ERROR', 'Erreur mise à jour: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, asset)
}

@['/api/v1/assets/:id'; 'delete']
pub fn (mut app App) delete_asset(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Autorisation: seul un administrateur peut supprimer un asset
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Seul un administrateur peut supprimer un asset',
			.forbidden, '')
	}

	controllers.delete_asset_by_id(mut app.db, id) or {
		error_msg := err.msg()
		if error_msg.contains('NOT_FOUND') {
			return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Asset non trouvé',
				.not_found, '')
		}
		return responses.respond_error(mut ctx.Context, 'DELETE_ERROR', 'Erreur suppression: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, {
		'message': 'Asset supprimé avec succès'
	})
}

// ============ AUTH ============
@['/api/v1/auth/login'; 'post']
pub fn (mut app App) login(mut ctx Context) veb.Result {
	req := json.decode(dto.LoginRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	auth_response := controllers.authenticate(mut app.db, req.email, req.password) or {
		return responses.respond_error(mut ctx.Context, 'INVALID_CREDENTIALS', 'Identifiants invalides',
			.unauthorized, '')
	}

	return responses.respond_ok(mut ctx.Context, auth_response)
}

@['/api/v1/auth/register'; 'post']
pub fn (mut app App) register(mut ctx Context) veb.Result {
	req := json.decode(dto.RegisterUserRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'Json Invalide'
		}, '')
	}

	registered := controllers.register_user(mut app.db, req) or {
		error_msg := err.msg()
		if error_msg.contains('already') {
			return responses.respond_error(mut ctx.Context, 'DUPLICATE_USER', error_msg,
				.conflict, '')
		}
		return responses.respond_error(mut ctx.Context, 'REGISTER_ERROR', error_msg, .internal_server_error,
			'')
	}

	return responses.respond_ok(mut ctx.Context, registered)
}

// ============ USERS ============
@['/api/v1/users'; 'get']
pub fn (mut app App) get_users(mut ctx Context) veb.Result {
	eprintln('=== GET_USERS CALLED ===')
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Seul un admin peut récupérer tous les utilisateurs
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Accès refusé',
			.forbidden, '')
	}

	eprintln('=== Getting users from controller ===')
	users := controllers.get_all_users(mut app.db) or {
		eprintln('Error getting users: ${err}')
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service',
			.internal_server_error, '')
	}

	eprintln('=== Users retrieved: ${users.len} ===')
	return responses.respond_ok(mut ctx.Context, users)
}

// ============ LOCATIONS ============
@['/api/v1/locations'; 'get']
pub fn (mut app App) list_locations(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// TODO: Fix locations service
	locations := controllers.get_locations_list(mut app.db) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service',
			.internal_server_error, '')
	}

	// locations := []dto.LocationResponse{}

	return responses.respond_ok(mut ctx.Context, locations)
}

@['/api/v1/locations/:id'; 'get']
pub fn (mut app App) get_location(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	location := controllers.get_location_by_id_response(mut app.db, id) or {
		return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Location non trouvée',
			.not_found, '')
	}

	return responses.respond_ok(mut ctx.Context, location)
}

@['/api/v1/locations'; 'post']
pub fn (mut app App) create_location(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Seul un admin peut créer une localisation
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Seul un administrateur peut ajouter une localisation',
			.forbidden, '')
	}

	req := json.decode(dto.CreateLocationRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	location := controllers.create_location_from_request(mut app.db, req) or {
		error_msg := err.msg()
		if error_msg.contains('DUPLICATE_LOCATION') {
			return responses.respond_error(mut ctx.Context, 'DUPLICATE_LOCATION', 'Ce nom de localisation existe déjà',
				.conflict, '')
		}
		return responses.respond_error(mut ctx.Context, 'CREATE_ERROR', 'Erreur création: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, location)
}

@['/api/v1/locations/:id'; 'put']
pub fn (mut app App) update_location(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Seul un admin peut modifier une localisation
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Seul un administrateur peut modifier une localisation',
			.forbidden, '')
	}

	req := json.decode(dto.UpdateLocationRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	location := controllers.update_location_from_request(mut app.db, id, req) or {
		error_msg := err.msg()
		if error_msg.contains('NOT_FOUND') {
			return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Localisation non trouvée',
				.not_found, '')
		}
		return responses.respond_error(mut ctx.Context, 'UPDATE_ERROR', 'Erreur mise à jour: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, location)
}

@['/api/v1/locations/:id'; 'delete']
pub fn (mut app App) delete_location(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	// Seul un admin peut supprimer une localisation
	if ctx.role.to_lower() != 'admin' {
		return responses.respond_error(mut ctx.Context, 'FORBIDDEN', 'Seul un administrateur peut supprimer une localisation',
			.forbidden, '')
	}

	controllers.delete_location_by_id(mut app.db, id) or {
		error_msg := err.msg()
		if error_msg.contains('NOT_FOUND') {
			return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Localisation non trouvée',
				.not_found, '')
		}
		if error_msg.contains('CANNOT_DELETE') {
			return responses.respond_error(mut ctx.Context, 'CANNOT_DELETE', 'Impossible de supprimer une localisation avec des assets associés',
				.conflict, '')
		}
		return responses.respond_error(mut ctx.Context, 'DELETE_ERROR', 'Erreur suppression: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, {
		'message': 'Localisation supprimée avec succès'
	})
}

// ============ LOCATIONS ADDITIONAL ROUTES ============
@['/api/v1/locations/active'; 'get']
pub fn (mut app App) active_locations(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	locations := controllers.get_active_locations_list(mut app.db) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, locations)
}

@['/api/v1/locations/type/:type'; 'get']
pub fn (mut app App) locations_by_type(mut ctx Context, typ string) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	locations := controllers.get_locations_by_type(mut app.db, typ) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, locations)
}

@['/api/v1/locations/:id/stats'; 'get']
pub fn (mut app App) location_stats(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	stats := controllers.get_location_stats(mut app.db, id) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur statistiques',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, stats)
}

@['/api/v1/locations/stats'; 'get']
pub fn (mut app App) all_locations_stats(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	stats := controllers.get_all_locations_stats(mut app.db) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur statistiques',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, stats)
}

// ============ MAINTENANCE ============
@['/api/v1/maintenance'; 'get']
pub fn (mut app App) list_maintenance(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	maintenance := controllers.get_maintenance_list(mut app.db) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, maintenance)
}

@['/api/v1/maintenance/upcoming/:days'; 'get']
pub fn (mut app App) get_upcoming_maintenance(mut ctx Context, days int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	maintenance := controllers.get_upcoming_maintenance(mut app.db, days) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur service',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, maintenance)
}

@['/api/v1/maintenance/:id'; 'get']
pub fn (mut app App) get_maintenance(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	maintenance := controllers.get_maintenance_by_id_response(mut app.db, id) or {
		return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Maintenance non trouvée',
			.not_found, '')
	}

	return responses.respond_ok(mut ctx.Context, maintenance)
}

@['/api/v1/maintenance'; 'post']
pub fn (mut app App) create_maintenance(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	req := json.decode(dto.CreateMaintenanceRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	maintenance := controllers.create_maintenance_from_request(mut app.db, req) or {
		error_msg := err.msg()
		return responses.respond_error(mut ctx.Context, 'CREATE_ERROR', 'Erreur création: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, maintenance)
}

@['/api/v1/maintenance/:id'; 'put']
pub fn (mut app App) update_maintenance(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	req := json.decode(dto.UpdateMaintenanceRequest, ctx.req.data) or {
		return responses.respond_validation_error(mut ctx.Context, {
			'body': 'JSON invalide'
		}, '')
	}

	maintenance := controllers.update_maintenance_from_request(mut app.db, id, req) or {
		error_msg := err.msg()
		if error_msg.contains('NOT_FOUND') {
			return responses.respond_error(mut ctx.Context, 'NOT_FOUND', 'Maintenance non trouvée',
				.not_found, '')
		}
		return responses.respond_error(mut ctx.Context, 'UPDATE_ERROR', 'Erreur mise à jour: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, maintenance)
}

@['/api/v1/maintenance/:id'; 'delete']
pub fn (mut app App) delete_maintenance(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	controllers.delete_maintenance_by_id(mut app.db, id) or {
		error_msg := err.msg()
		return responses.respond_error(mut ctx.Context, 'DELETE_ERROR', 'Erreur suppression: ' +
			error_msg, .internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, {
		'message': 'Maintenance supprimée avec succès'
	})
}

// ============ MAINTENANCE STATS ============
@['/api/v1/maintenance/stats'; 'get']
pub fn (mut app App) maintenance_stats(mut ctx Context) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	stats := controllers.get_maintenance_stats(mut app.db) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur récupération statistiques',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, stats)
}

@['/api/v1/maintenance/asset/:id'; 'get']
pub fn (mut app App) maintenance_by_asset(mut ctx Context, id int) veb.Result {
	if !ctx.is_authenticated() {
		return responses.respond_error(mut ctx.Context, 'UNAUTHORIZED', 'Token invalide',
			.unauthorized, '')
	}

	maintenance := controllers.get_maintenance_by_asset(mut app.db, id) or {
		return responses.respond_error(mut ctx.Context, 'SERVICE_ERROR', 'Erreur récupération maintenances',
			.internal_server_error, '')
	}

	return responses.respond_ok(mut ctx.Context, maintenance)
}

fn (ctx Context) is_authenticated() bool {
	return ctx.user_id > 0
}
