BEGIN;
ALTER TABLE seguridad.usuario ADD COLUMN IF NOT EXISTS id_empresa integer REFERENCES empresa.empresa(id);
ALTER TABLE seguridad.usuario ADD COLUMN IF NOT EXISTS es_superadmin boolean NOT NULL DEFAULT false;
-- La cuenta propietaria observada en pgAdmin es ID 1. No promover otras cuentas.
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM seguridad.usuario u JOIN seguridad.rol r ON r.id=u.id_rol WHERE u.id=1 AND r.nombre='Administrador' AND u.activo AND u.id_empresa IS NULL) THEN
  RAISE EXCEPTION 'Confirme el ID de la cuenta propietaria antes de aplicar esta migración';
 END IF;
END $$;
UPDATE seguridad.usuario SET es_superadmin=true WHERE id=1 AND id_empresa IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS usuario_superadmin_unico ON seguridad.usuario(es_superadmin) WHERE es_superadmin;
CREATE INDEX IF NOT EXISTS usuario_empresa_idx ON seguridad.usuario(id_empresa);
-- Rol restringido utilizado exclusivamente por el servicio CRUD en transacciones de empresa.
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_roles WHERE rolname='gestock_empresa') THEN CREATE ROLE gestock_empresa NOLOGIN NOSUPERUSER NOBYPASSRLS; END IF;
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='gestock_app') THEN GRANT gestock_empresa TO gestock_app; END IF;
END $$;
GRANT USAGE ON SCHEMA empresa,inventario,seguridad TO gestock_empresa;
GRANT SELECT,UPDATE ON empresa.empresa TO gestock_empresa;
GRANT SELECT,INSERT,UPDATE ON inventario.bodega TO gestock_empresa;
GRANT SELECT,INSERT,UPDATE,DELETE ON inventario.producto TO gestock_empresa;
GRANT SELECT,INSERT ON inventario.movimiento TO gestock_empresa;
GRANT SELECT ON inventario.categoria TO gestock_empresa;
GRANT SELECT(activo,id_empresa) ON seguridad.usuario TO gestock_empresa;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA inventario TO gestock_empresa;
CREATE OR REPLACE FUNCTION empresa.ambito_actual() RETURNS integer LANGUAGE sql STABLE AS $$ SELECT NULLIF(current_setting('gestock.empresa_id',true),'')::integer $$;
DO $$
DECLARE tabla text; criterio text;
BEGIN
 FOR tabla,criterio IN SELECT * FROM (VALUES
 ('empresa.empresa','id = empresa.ambito_actual()'),
 ('inventario.bodega','id_empresa = empresa.ambito_actual()'),
 ('inventario.producto','EXISTS (SELECT 1 FROM inventario.bodega b WHERE b.id=producto.id_bodega AND b.id_empresa=empresa.ambito_actual())'),
 ('inventario.movimiento','EXISTS (SELECT 1 FROM inventario.bodega b WHERE b.id=movimiento.id_bodega AND b.id_empresa=empresa.ambito_actual()) AND EXISTS (SELECT 1 FROM inventario.producto p WHERE p.id=movimiento.id_producto)'),
 ('seguridad.usuario','id_empresa = empresa.ambito_actual()')
 ) t(tabla,criterio)
 LOOP
  EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY',tabla);
  EXECUTE format('DROP POLICY IF EXISTS gestock_ambito ON %s',tabla);
  EXECUTE format('CREATE POLICY gestock_ambito ON %s TO PUBLIC USING (current_user <> ''gestock_empresa'' OR (%s)) WITH CHECK (current_user <> ''gestock_empresa'' OR (%s))',tabla,criterio,criterio);
 END LOOP;
END $$;
COMMIT;
