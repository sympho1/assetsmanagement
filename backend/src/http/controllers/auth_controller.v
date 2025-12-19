module controllers

import db.pg
import src.services
import src.http.dto
// import src.http.responses
// import veb
import src.models

pub fn authenticate(mut db pg.DB, email string, password string) !dto.AuthResponse {
    user := services.login(mut db, email, password) or {
        return error('Invalid credentials')
    }

    return dto.AuthResponse{
        token: user.token
        user_id: user.id
        role: user.role
    }
}

// Enregistrement d'un nouvel utilisateur
pub fn register_user(mut db pg.DB, req dto.RegisterUserRequest) !dto.RegisterUserResponse {
    user := services.register_user(mut db, req) or {
        return error(err.msg())
    }

    return dto.RegisterUserResponse{
        id: user.id
        email: user.email
        role: user.role.str()
    }
}

// get_current_user retourne les infos de l'utilisateur authentifié
pub fn get_current_user(mut db pg.DB, user_id int) !dto.UserInfoResponse {
    user_param := user_id
    users := sql db {
        select from models.User where id == user_param limit 1
    } or {
        return error('DB error: ${err}')
    }

    if users.len == 0 {
        return error('User not found')
    }

    user := users.first()

    return dto.UserInfoResponse{
        id:         user.id
        email:      user.email
        role:       user.role.str()
        matricule:  user.matricule
        department: user.department
        phone:      user.phone
        created_at: user.created_at.str()
    }
}

// get_all_users retourne tous les utilisateurs (admin only)
pub fn get_all_users(mut db pg.DB) ![]dto.UserInfoResponse {
    users := sql db {
        select from models.User order by email
    } or {
        return error('DB error: ${err}')
    }

    return users.map(dto.UserInfoResponse{
        id:         it.id
        email:      it.email
        role:       it.role.str()
        matricule:  it.matricule
        department: it.department
        phone:      it.phone
        created_at: it.created_at.str()
    })
}

