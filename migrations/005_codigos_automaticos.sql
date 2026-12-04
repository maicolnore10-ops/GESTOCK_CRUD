BEGIN;

-- Los códigos históricos permanecen intactos. Las secuencias no retroceden.
LOCK TABLE inventario.bodega, inventario.producto IN SHARE ROW EXCLUSIVE MODE;
CREATE SEQUENCE IF NOT EXISTS inventario.bodega_codigo_seq AS bigint START WITH 1;
CREATE SEQUENCE IF NOT EXISTS inventario.producto_codigo_seq AS bigint START WITH 1;

DO $$
DECLARE
    maximo bigint;
    ultimo bigint;
    utilizado boolean;
BEGIN
    SELECT COALESCE(MAX(substring(codigo FROM '^BOD-([0-9]{1,18})$')::bigint),0)
      INTO maximo FROM inventario.bodega;
    SELECT last_value, is_called INTO ultimo, utilizado FROM inventario.bodega_codigo_seq;
    IF maximo > ultimo OR (maximo = ultimo AND NOT utilizado) THEN
        PERFORM setval('inventario.bodega_codigo_seq', maximo, true);
    END IF;

    SELECT COALESCE(MAX(substring(codigo FROM '^PROD-([0-9]{1,18})$')::bigint),0)
      INTO maximo FROM inventario.producto;
    SELECT last_value, is_called INTO ultimo, utilizado FROM inventario.producto_codigo_seq;
    IF maximo > ultimo OR (maximo = ultimo AND NOT utilizado) THEN
        PERFORM setval('inventario.producto_codigo_seq', maximo, true);
    END IF;
END
$$;

-- No trunca el código cuando el número supera el ancho inicial.
CREATE OR REPLACE FUNCTION inventario.formatear_codigo(prefijo text, numero bigint, ancho integer)
RETURNS text LANGUAGE sql IMMUTABLE STRICT AS $$
    SELECT prefijo || lpad(numero::text, greatest(ancho, length(numero::text)), '0');
$$;

ALTER TABLE inventario.bodega
    ALTER COLUMN codigo SET DEFAULT inventario.formatear_codigo('BOD-', nextval('inventario.bodega_codigo_seq'), 3);
ALTER TABLE inventario.producto
    ALTER COLUMN codigo SET DEFAULT inventario.formatear_codigo('PROD-', nextval('inventario.producto_codigo_seq'), 4);

COMMIT;
