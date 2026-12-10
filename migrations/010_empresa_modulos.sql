BEGIN;
ALTER TABLE empresa.empresa ADD COLUMN IF NOT EXISTS configurada boolean NOT NULL DEFAULT true,
 ADD COLUMN IF NOT EXISTS razon_social text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS nit text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS matricula_mercantil text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS domicilio text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS ciudad text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS departamento text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS representante_legal text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS telefono text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS correo_datos text NOT NULL DEFAULT '',
 ADD COLUMN IF NOT EXISTS sitio_web text NOT NULL DEFAULT '';
-- Existing independent administrators complete the new profile once, without deleting business data.
UPDATE empresa.empresa e SET configurada=false
WHERE EXISTS (SELECT 1 FROM seguridad.usuario u JOIN seguridad.rol r ON r.id=u.id_rol WHERE u.id_empresa=e.id AND NOT u.es_superadmin AND r.nombre='Administrador')
AND NOT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema='empresa' AND table_name='programacion');
ALTER TABLE inventario.categoria ADD COLUMN IF NOT EXISTS id_empresa integer REFERENCES empresa.empresa(id);
ALTER TABLE inventario.categoria DROP CONSTRAINT IF EXISTS categoria_nombre_key;
CREATE UNIQUE INDEX IF NOT EXISTS categoria_nombre_global ON inventario.categoria(lower(nombre)) WHERE id_empresa IS NULL;
CREATE UNIQUE INDEX IF NOT EXISTS categoria_nombre_empresa ON inventario.categoria(id_empresa,lower(nombre)) WHERE id_empresa IS NOT NULL;
-- Keep original catalog for unassigned legacy warehouses; copy only categories actually used by each company.
INSERT INTO inventario.categoria(nombre,activo,id_empresa)
SELECT DISTINCT c.nombre,c.activo,b.id_empresa FROM inventario.producto p JOIN inventario.bodega b ON b.id=p.id_bodega
JOIN inventario.categoria c ON c.id=p.id_categoria WHERE b.id_empresa IS NOT NULL AND c.id_empresa IS NULL
ON CONFLICT DO NOTHING;
UPDATE inventario.producto p SET id_categoria=n.id FROM inventario.bodega b,inventario.categoria c,inventario.categoria n
WHERE b.id=p.id_bodega AND c.id=p.id_categoria AND c.id_empresa IS NULL AND n.id_empresa=b.id_empresa AND lower(n.nombre)=lower(c.nombre);
ALTER TABLE inventario.categoria ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS gestock_ambito ON inventario.categoria;
CREATE POLICY gestock_ambito ON inventario.categoria TO PUBLIC USING (current_user<>'gestock_empresa' OR id_empresa=empresa.ambito_actual()) WITH CHECK (current_user<>'gestock_empresa' OR id_empresa=empresa.ambito_actual());
DROP POLICY IF EXISTS gestock_ambito ON inventario.producto;
CREATE POLICY gestock_ambito ON inventario.producto TO PUBLIC USING (current_user<>'gestock_empresa' OR EXISTS(SELECT 1 FROM inventario.bodega b WHERE b.id=producto.id_bodega AND b.id_empresa=empresa.ambito_actual()))
WITH CHECK (current_user<>'gestock_empresa' OR (EXISTS(SELECT 1 FROM inventario.bodega b WHERE b.id=producto.id_bodega AND b.id_empresa=empresa.ambito_actual()) AND EXISTS(SELECT 1 FROM inventario.categoria c WHERE c.id=producto.id_categoria AND c.id_empresa=empresa.ambito_actual())));
-- When the platform owner assigns a legacy warehouse, preserve products and create
-- a matching category in its destination company, rather than leaking the source catalog.
CREATE OR REPLACE FUNCTION empresa.reasignar_categorias_bodega() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
 INSERT INTO inventario.categoria(nombre,activo,id_empresa)
 SELECT DISTINCT c.nombre,c.activo,NEW.id_empresa FROM inventario.producto p JOIN inventario.categoria c ON c.id=p.id_categoria
 WHERE p.id_bodega=NEW.id AND c.id_empresa IS DISTINCT FROM NEW.id_empresa
 ON CONFLICT DO NOTHING;
 UPDATE inventario.producto p SET id_categoria=n.id FROM inventario.categoria c,inventario.categoria n
 WHERE p.id_bodega=NEW.id AND p.id_categoria=c.id AND c.id_empresa IS DISTINCT FROM NEW.id_empresa
 AND n.id_empresa IS NOT DISTINCT FROM NEW.id_empresa AND lower(n.nombre)=lower(c.nombre);
 RETURN NEW;
END $$;
DROP TRIGGER IF EXISTS gestock_reasignar_categoria ON inventario.bodega;
CREATE TRIGGER gestock_reasignar_categoria AFTER UPDATE OF id_empresa ON inventario.bodega
FOR EACH ROW WHEN (OLD.id_empresa IS DISTINCT FROM NEW.id_empresa) EXECUTE FUNCTION empresa.reasignar_categorias_bodega();
CREATE TABLE IF NOT EXISTS empresa.programacion (
 id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY, id_empresa integer REFERENCES empresa.empresa(id),
 equipo text NOT NULL, tipo text NOT NULL CHECK(tipo IN ('Preventivo','Correctivo','Predictivo')),
 fecha date NOT NULL, estado text NOT NULL DEFAULT 'Pendiente' CHECK(estado IN ('Pendiente','En Proceso','Completado'))
);
CREATE TABLE IF NOT EXISTS empresa.incidencia (
 id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY, id_empresa integer REFERENCES empresa.empresa(id),
 titulo text NOT NULL, prioridad text NOT NULL CHECK(prioridad IN ('Baja','Media','Alta','Crítica')), descripcion text NOT NULL,
 reportado_por text NOT NULL, estado text NOT NULL CHECK(estado IN ('En Revisión','Pendiente','Resuelto')), fecha timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS empresa.auditoria (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, id_empresa integer REFERENCES empresa.empresa(id),
 usuario text NOT NULL, accion text NOT NULL, entidad text NOT NULL, detalles text NOT NULL, fecha timestamptz NOT NULL DEFAULT now()
);
-- Trigger with narrowly scoped SECURITY DEFINER for inserts from the restricted CRUD role.
CREATE OR REPLACE FUNCTION empresa.registrar_auditoria() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path=pg_catalog AS $$
DECLARE d jsonb; eid integer; etiqueta text; operacion text;
BEGIN
 IF TG_OP='DELETE' THEN d=to_jsonb(OLD); ELSE d=to_jsonb(NEW); END IF;
 IF TG_TABLE_NAME='producto' OR TG_TABLE_NAME='movimiento' THEN
   SELECT id_empresa INTO eid FROM inventario.bodega WHERE id=(d->>'id_bodega')::int;
 ELSE eid=(d->>'id_empresa')::int; END IF;
 IF TG_TABLE_NAME='empresa' THEN eid=(d->>'id')::int; END IF;
 etiqueta=COALESCE(d->>'nombre',d->>'titulo',d->>'equipo',d->>'tipo',d->>'id');
 operacion=CASE TG_OP WHEN 'INSERT' THEN 'CREAR' WHEN 'UPDATE' THEN 'ACTUALIZAR' ELSE 'ELIMINAR' END;
 INSERT INTO empresa.auditoria(id_empresa,usuario,accion,entidad,detalles) VALUES(eid,COALESCE(NULLIF(current_setting('gestock.usuario',true),''),d->>'responsable',d->>'reportado_por','Sistema'),operacion,TG_TABLE_NAME||': '||etiqueta,'Registro #'||(d->>'id'));
 IF TG_OP='DELETE' THEN RETURN OLD; END IF; RETURN NEW;
END $$;
DO $$ DECLARE t text; BEGIN
 FOR t IN SELECT unnest(ARRAY['inventario.producto','inventario.bodega','inventario.categoria','inventario.movimiento','empresa.programacion','empresa.incidencia','empresa.empresa'])
 LOOP
 EXECUTE format('DROP TRIGGER IF EXISTS gestock_audit ON %s',t);
 EXECUTE format('CREATE TRIGGER gestock_audit AFTER INSERT OR UPDATE OR DELETE ON %s FOR EACH ROW EXECUTE FUNCTION empresa.registrar_auditoria()',t);
 END LOOP;
END $$;
CREATE INDEX IF NOT EXISTS auditoria_empresa_fecha ON empresa.auditoria(id_empresa,fecha DESC);
CREATE INDEX IF NOT EXISTS programacion_empresa ON empresa.programacion(id_empresa);
CREATE INDEX IF NOT EXISTS incidencia_empresa ON empresa.incidencia(id_empresa);
DO $$ BEGIN
 IF EXISTS(SELECT 1 FROM pg_roles WHERE rolname='gestock_app') THEN
 GRANT SELECT,INSERT,UPDATE ON inventario.categoria TO gestock_app;
 GRANT USAGE,SELECT ON SEQUENCE inventario.categoria_id_seq TO gestock_app;
 GRANT SELECT,INSERT,UPDATE ON empresa.programacion,empresa.incidencia TO gestock_app;
 GRANT SELECT ON empresa.auditoria TO gestock_app;
 GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA empresa TO gestock_app;
 END IF;
END $$;
COMMIT;
