BEGIN;

CREATE SCHEMA empresa;
CREATE SCHEMA inventario;
CREATE SCHEMA seguridad;

CREATE FUNCTION public.actualizar_fecha_modificacion() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.fecha_modificacion := now();
    RETURN NEW;
END;
$$;

CREATE TABLE empresa.empresa (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre text NOT NULL CHECK (btrim(nombre) <> ''),
    correo text NOT NULL CHECK (btrim(correo) <> ''),
    moneda text NOT NULL CHECK (moneda IN ('COP', 'USD', 'EUR')),
    formato_fecha text NOT NULL CHECK (formato_fecha IN ('DD/MM/YYYY', 'YYYY-MM-DD', 'MM/DD/YYYY')),
    activo boolean NOT NULL DEFAULT true,
    fecha_creacion timestamptz NOT NULL DEFAULT now(),
    fecha_modificacion timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE inventario.categoria (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre text NOT NULL UNIQUE CHECK (btrim(nombre) <> ''),
    activo boolean NOT NULL DEFAULT true,
    fecha_creacion timestamptz NOT NULL DEFAULT now(),
    fecha_modificacion timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE inventario.bodega (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo text NOT NULL UNIQUE CHECK (btrim(codigo) <> ''),
    nombre text NOT NULL CHECK (btrim(nombre) <> ''),
    direccion text NOT NULL,
    ciudad text NOT NULL,
    telefono text NOT NULL,
    responsable text NOT NULL,
    capacidad integer NOT NULL CHECK (capacidad > 0),
    activo boolean NOT NULL DEFAULT true,
    fecha_creacion timestamptz NOT NULL DEFAULT now(),
    fecha_modificacion timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE inventario.producto (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_categoria integer NOT NULL REFERENCES inventario.categoria(id),
    id_bodega integer NOT NULL REFERENCES inventario.bodega(id),
    codigo text NOT NULL UNIQUE CHECK (btrim(codigo) <> ''),
    nombre text NOT NULL CHECK (btrim(nombre) <> ''),
    precio numeric(14,2) NOT NULL CHECK (precio >= 0),
    stock integer NOT NULL DEFAULT 0 CHECK (stock >= 0),
    stock_minimo integer NOT NULL DEFAULT 0 CHECK (stock_minimo >= 0),
    activo boolean NOT NULL DEFAULT true,
    fecha_creacion timestamptz NOT NULL DEFAULT now(),
    fecha_modificacion timestamptz NOT NULL DEFAULT now()
);

CREATE VIEW public.producto AS
SELECT id, id_categoria, id_bodega, codigo, nombre, precio, stock
FROM inventario.producto;

CREATE TABLE inventario.movimiento (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_producto integer NOT NULL REFERENCES inventario.producto(id),
    tipo text NOT NULL CHECK (tipo IN ('Entrada', 'Salida', 'Transferencia')),
    cantidad integer NOT NULL CHECK (cantidad > 0),
    responsable text NOT NULL,
    origen_destino text,
    activo boolean NOT NULL DEFAULT true,
    fecha timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE seguridad.rol (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre text NOT NULL UNIQUE,
    descripcion text
);

INSERT INTO seguridad.rol (nombre) VALUES
    ('Administrador'), ('Supervisor'), ('Operario'), ('Auditor'), ('Técnico de Mantenimiento');

CREATE TABLE seguridad.usuario (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    nombre text NOT NULL CHECK (btrim(nombre) <> ''),
    correo text NOT NULL CHECK (correo = lower(btrim(correo)) AND correo <> ''),
    contrasena_hash text NOT NULL,
    id_rol integer NOT NULL REFERENCES seguridad.rol(id),
    activo boolean NOT NULL DEFAULT true,
    creado_en timestamptz NOT NULL DEFAULT now(),
    UNIQUE (correo)
);

CREATE TABLE seguridad.sesion (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_usuario integer NOT NULL REFERENCES seguridad.usuario(id) ON DELETE CASCADE,
    token_hash text NOT NULL UNIQUE,
    refresh_hash text NOT NULL UNIQUE,
    navegador text NOT NULL DEFAULT '',
    ultima_actividad timestamptz NOT NULL DEFAULT now(),
    acceso_expira_en timestamptz NOT NULL,
    expira_en timestamptz NOT NULL,
    revocada_en timestamptz
);

CREATE INDEX sesion_por_usuario ON seguridad.sesion (id_usuario) WHERE revocada_en IS NULL;

CREATE TRIGGER empresa_fecha_modificacion BEFORE UPDATE ON empresa.empresa
FOR EACH ROW EXECUTE FUNCTION public.actualizar_fecha_modificacion();
CREATE TRIGGER categoria_fecha_modificacion BEFORE UPDATE ON inventario.categoria
FOR EACH ROW EXECUTE FUNCTION public.actualizar_fecha_modificacion();
CREATE TRIGGER bodega_fecha_modificacion BEFORE UPDATE ON inventario.bodega
FOR EACH ROW EXECUTE FUNCTION public.actualizar_fecha_modificacion();
CREATE TRIGGER producto_fecha_modificacion BEFORE UPDATE ON inventario.producto
FOR EACH ROW EXECUTE FUNCTION public.actualizar_fecha_modificacion();

COMMIT;
