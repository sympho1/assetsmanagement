module services

import db.pg
import src.models
import src.http.dto
import src.config
import crypto.hmac
import crypto.sha256
import encoding.base64
import json
import time

// get_secret_key renvoie la clé JWT.
// En production, JWT_SECRET DOIT être défini.
// get_secret_key renvoie la clé JWT de manière cohérente.
// En production, JWT_SECRET DOIT être défini.
// En développement, utilise une clé par défaut.
fn get_secret_key() string {
	app_config := config.get_app_config()
	return app_config.jwt_secret
}

pub struct AuthService {}

pub fn (s AuthService) hash_password(password string) string {
	// MVP: SHA256. Production: Utiliser bcrypt ou argon2
	// Pour améliorer la sécurité :
	// 1. Augmenter le "coût" de calcul
	// 2. Ajouter un salt unique par mot de passe
	if password.len < 8 {
		panic('Password must be at least 8 characters')
	}
	return sha256.hexhash(password)
}

pub fn (s AuthService) verify_password(plain string, hashed string) bool {
	return s.hash_password(plain) == hashed
}

struct JwtHeader {
	alg string
	typ string
}

pub struct JwtPayload {
pub:
	sub  string // User ID
	role string
	exp  i64
	iat  i64
}

// generate_token crée un JWT valide 24h
pub fn (s AuthService) generate_token(user models.User) !string {
	header := JwtHeader{
		alg: 'HS256'
		typ: 'JWT'
	}
	payload := JwtPayload{
		sub:  user.id.str()
		role: user.role.str()
		exp:  time.now().add(24 * time.hour).unix()
		iat:  time.now().unix()
	}

	header_json := json.encode(header)
	payload_json := json.encode(payload)

	header_b64 := base64.url_encode_str(header_json)
	payload_b64 := base64.url_encode_str(payload_json)

	signature := hmac.new(get_secret_key().bytes(), '${header_b64}.${payload_b64}'.bytes(),
		sha256.sum, sha256.block_size)
	signature_b64 := base64.url_encode(signature)

	return '${header_b64}.${payload_b64}.${signature_b64}'
}

// verify_token valide un JWT et retourne son payload
pub fn (s AuthService) verify_token(token string) !JwtPayload {
	parts := token.split('.')
	if parts.len != 3 {
		return error('Invalid token format')
	}

	header_b64 := parts[0]
	payload_b64 := parts[1]
	signature_b64 := parts[2]

	// Vérifier la signature
	expected_sig := hmac.new(get_secret_key().bytes(), '${header_b64}.${payload_b64}'.bytes(),
		sha256.sum, sha256.block_size)
	expected_sig_b64 := base64.url_encode(expected_sig)

	if signature_b64 != expected_sig_b64 {
		return error('Invalid signature')
	}

	// Décoder le payload
	payload_json := base64.url_decode_str(payload_b64)
	payload := json.decode(JwtPayload, payload_json)!

	// Vérifier l'expiration
	if time.now().unix() > payload.exp {
		return error('Token expired')
	}

	return payload
}

// Simple struct utilisé par le contrôleur d'authentification
pub struct LoginUser {
pub:
	id    int
	role  string
	token string
}

// login authentifie un utilisateur et retourne un token JWT
pub fn login(mut db pg.DB, email string, password string) !LoginUser {
	// Récupérer l'utilisateur par email
	email_param := email
	users := sql db {
		select from models.User where email == email_param limit 1
	} or {
		return error('DB error: ${err}')
	}

	if users.len == 0 {
		return error('Invalid credentials')
	}

	user := users.first()

	// Vérifier le mot de passe
	s := AuthService{}
	if !s.verify_password(password, user.password_hash) {
		return error('Invalid credentials')
	}

	// Générer un token JWT
	token := s.generate_token(user) or {
		return error('Failed to generate token')
	}

	return LoginUser{
		id:    user.id
		role:  user.role.str()
		token: token
	}
}

// register_user crée un nouvel utilisateur
pub fn register_user(mut db pg.DB, req dto.RegisterUserRequest) !models.User {

	// Vérifier si l'email existe déjà
	email_param := req.email
	existing := sql db {
		select from models.User where email == email_param limit 1
	} or { return error('DB error : ${err}') }

	if existing.len > 0 {
		return error('Email already registered')
	}

	// Vérifier si le matricule existe déjà
	if req.matricule != none {
		matricule_param := req.matricule
		mat_existing := sql db {
			select from models.User where matricule == matricule_param limit 1
		} or { return error('DB error: ${err}') }

		if mat_existing.len > 0 {
			return error('Matricule already registered')
		}
	}

	// Préparer les champs
	s := AuthService{}
	hashed := s.hash_password(req.password)

	// Mapper le rôle string vers l'enum, défaut: user
	mut role := models.UserRole.user

	if r := req.role {
		role = match r.to_lower() {
			'admin' { models.UserRole.admin }
			'manager' { models.UserRole.manager }
			'technician' { models.UserRole.technician }
			'auditor' { models.UserRole.auditor }
			'user' { models.UserRole.user }
			else { models.UserRole.user }
		}
	}

	mut user := models.User{
		email:         req.email
		password_hash: hashed
		role:          role
		matricule:     req.matricule or { '' }
		department:    req.department or { '' }
		phone:         req.phone or { '' }
		created_at:    time.now()
	}

	// Insertion
	sql db {
		insert user into models.User
	} or {
		return error('DB error: ${err}')
	}

	// Récupération (si l'ORM ne remplit pas l'id)
	if user.id == 0 {
		email_from_ml := user.email
		users := sql db {
			select from models.User where email == email_from_ml limit 1
		} or {
			return error('DB error after insert: ${err}')
		}
		if users.len == 0 {
			return error('Insert verification failed')
		}
		user = users.first()
	}

	return user
}
