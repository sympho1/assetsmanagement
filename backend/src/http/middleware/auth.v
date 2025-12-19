module middleware


import src.services



pub struct AuthContext {
    pub:
    user_id int
    role    string
}

// check_auth vérifie le header Authorization et renvoie (user_id, role)
// En cas d'échec, retourne une erreur avec une raison exploitable (utile en dev)
pub fn check_auth(auth_header string) !(int, string) {
    if auth_header == '' {
        return error('Authorization header manquant')
    }
    if !auth_header.starts_with('Bearer ') {
        return error('Format Authorization invalide (préfixe Bearer manquant)')
    }

    // Nettoyage: enlever espaces superflus
    token := auth_header.after('Bearer ').trim_space()
    if token.len == 0 {
        return error('Token vide')
    }

    auth_service := services.AuthService{}
    payload := auth_service.verify_token(token) or {
        // Propage le message interne (ex: Invalid signature / Token expired) — le caller décidera d'afficher ou non.
        return error(err.msg())
    }

    user_id := payload.sub.int()
    if user_id <= 0 {
        return error('Sujet (sub) invalide')
    }
    return user_id, payload.role
}