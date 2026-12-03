BEGIN;
-- NULL significa heredar los permisos del rol; un arreglo vacío no concede módulos.
ALTER TABLE seguridad.usuario
  ADD COLUMN IF NOT EXISTS permisos_modulos text[];
COMMIT;
