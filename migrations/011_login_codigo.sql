BEGIN;
CREATE TABLE IF NOT EXISTS seguridad.login_codigo (
 id_usuario integer PRIMARY KEY REFERENCES seguridad.usuario(id) ON DELETE CASCADE,
 desafio_hash text NOT NULL UNIQUE,
 codigo_hash text NOT NULL,
 credencial_hash text NOT NULL,
 correo text NOT NULL,
 expira_en timestamptz NOT NULL,
 enviado_en timestamptz NOT NULL,
 ventana_inicio timestamptz NOT NULL,
 solicitudes integer NOT NULL CHECK(solicitudes BETWEEN 1 AND 5),
 intentos integer NOT NULL DEFAULT 0 CHECK(intentos BETWEEN 0 AND 5),
 consumido boolean NOT NULL DEFAULT false
);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='gestock_app') THEN
 GRANT SELECT,INSERT,UPDATE,DELETE ON seguridad.login_codigo TO gestock_app;
 END IF;
END $$;
COMMIT;
