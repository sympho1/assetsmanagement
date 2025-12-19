module dto


pub struct LoginRequest {
pub:
    email    string
    password string
}

pub struct AuthResponse {
pub:
    token string
    user_id int
    role string
}

// Requête d'enregistrement d'utilisateur
pub struct RegisterUserRequest {
pub:
    email      string
    password   string
    role       ?string
    matricule  ?string
    department ?string
    phone      ?string
}


// Réponse pour /auth/me
pub struct UserInfoResponse {
    pub:
    id         int
    email      string
    role       string
    matricule  string
    department string
    phone      string
    created_at string
}

// Réponse minimale après création
pub struct RegisterUserResponse {
pub:
    id    int
    email string
    role  string
}
