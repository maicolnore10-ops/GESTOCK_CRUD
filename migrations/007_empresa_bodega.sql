BEGIN;
ALTER TABLE inventario.bodega ADD COLUMN IF NOT EXISTS id_empresa integer REFERENCES empresa.empresa(id);
CREATE INDEX IF NOT EXISTS bodega_empresa_idx ON inventario.bodega(id_empresa);
ALTER TABLE inventario.movimiento ADD COLUMN IF NOT EXISTS id_bodega integer REFERENCES inventario.bodega(id);
-- Los movimientos antiguos solo se asocian cuando el nombre histórico identifica una bodega única.
UPDATE inventario.movimiento m SET id_bodega=b.id
FROM (SELECT nombre, min(id) AS id FROM inventario.bodega GROUP BY nombre HAVING count(*)=1) b
WHERE m.id_bodega IS NULL AND m.bodega_nombre=b.nombre;
CREATE INDEX IF NOT EXISTS movimiento_bodega_fecha_idx ON inventario.movimiento(id_bodega,fecha DESC);
COMMIT;
