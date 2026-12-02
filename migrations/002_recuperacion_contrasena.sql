BEGIN;
CREATE TABLE IF NOT EXISTS seguridad.recuperacion_contrasena (
    id_usuario integer PRIMARY KEY REFERENCES seguridad.usuario(id) ON DELETE CASCADE,
    codigo_hash text,
    codigo_expira_en timestamptz NOT NULL,
    intentos integer NOT NULL DEFAULT 0 CHECK (intentos BETWEEN 0 AND 5),
    solicitado_en timestamptz NOT NULL,
    ventana_inicio timestamptz NOT NULL,
    solicitudes integer NOT NULL DEFAULT 1 CHECK (solicitudes BETWEEN 1 AND 5),
    token_hash text UNIQUE,
    token_expira_en timestamptz
);
COMMIT;
