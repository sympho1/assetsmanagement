module dto

import time

// Requête de création d'une opération (MVP: Maintenance)
pub struct CreateOperationRequest {
    pub:
    asset_id         int
    maintenance_type string
    scheduled_date   ?time.Time
    cost             ?f64
    notes            ?string
}

// Réponse minimale pour une opération
pub struct OperationResponse {
    pub:
    id int
    // ... autres champs à compléter selon les besoins
}
