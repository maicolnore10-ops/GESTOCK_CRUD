BEGIN;
ALTER TABLE seguridad.usuario ADD COLUMN IF NOT EXISTS google_sub text;
CREATE UNIQUE INDEX IF NOT EXISTS usuario_google_sub_unique ON seguridad.usuario(google_sub) WHERE google_sub IS NOT NULL;
COMMIT;
