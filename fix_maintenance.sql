-- Créer une table temporaire avec la bonne structure
DROP TABLE IF EXISTS Maintenance_New;
CREATE TABLE Maintenance_New (
    id SERIAL PRIMARY KEY,
    asset_id INTEGER NOT NULL,
    maintenance_type VARCHAR NOT NULL,
    status VARCHAR NOT NULL DEFAULT 'scheduled',
    scheduled_date TIMESTAMP NOT NULL,
    completed_date TIMESTAMP,
    cost FLOAT DEFAULT 0.0,
    notes TEXT,
    FOREIGN KEY (asset_id) REFERENCES Asset(id)
);

-- Copier les données de l'ancienne table
INSERT INTO Maintenance_New (id, asset_id, maintenance_type, status, scheduled_date, completed_date, cost, notes)
SELECT id, asset_id, maintenance_type, status, scheduled_date, completed_date, cost, notes FROM Maintenance;

-- Supprimer l'ancienne table et renommer
DROP TABLE Maintenance;
ALTER TABLE Maintenance_New RENAME TO Maintenance;