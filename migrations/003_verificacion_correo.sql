BEGIN;
ALTER TABLE seguridad.usuario
  ADD COLUMN IF NOT EXISTS correo_verificado_en timestamptz,
  ADD COLUMN IF NOT EXISTS verificacion_pendiente boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS verificacion_codigo_hash text,
  ADD COLUMN IF NOT EXISTS verificacion_expira_en timestamptz,
  ADD COLUMN IF NOT EXISTS verificacion_intentos integer NOT NULL DEFAULT 0 CHECK (verificacion_intentos BETWEEN 0 AND 5),
  ADD COLUMN IF NOT EXISTS verificacion_solicitado_en timestamptz,
  ADD COLUMN IF NOT EXISTS verificacion_ventana_inicio timestamptz,
  ADD COLUMN IF NOT EXISTS verificacion_solicitudes integer NOT NULL DEFAULT 0 CHECK (verificacion_solicitudes BETWEEN 0 AND 5);
COMMIT;
