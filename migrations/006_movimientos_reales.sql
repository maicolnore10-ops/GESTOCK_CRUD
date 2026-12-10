BEGIN;
ALTER TABLE inventario.movimiento
  ADD COLUMN IF NOT EXISTS motivo text NOT NULL DEFAULT 'Sin especificar',
  ADD COLUMN IF NOT EXISTS observaciones text NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS estado text NOT NULL DEFAULT 'Validado'
    CHECK (estado IN ('Validado', 'Discrepancia')),
  ADD COLUMN IF NOT EXISTS codigo_producto text,
  ADD COLUMN IF NOT EXISTS nombre_producto text,
  ADD COLUMN IF NOT EXISTS bodega_nombre text,
  ADD COLUMN IF NOT EXISTS solicitud_id uuid;
CREATE UNIQUE INDEX IF NOT EXISTS movimiento_solicitud_unique ON inventario.movimiento(solicitud_id);
CREATE INDEX IF NOT EXISTS movimiento_fecha_idx ON inventario.movimiento(fecha DESC, id DESC);
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname='gestock_app') THEN
    GRANT SELECT, INSERT ON inventario.movimiento TO gestock_app;
    GRANT USAGE, SELECT ON SEQUENCE inventario.movimiento_id_seq TO gestock_app;
  END IF;
END $$;
COMMIT;
