const pool = require('./postgres');

const campos = `
  id, nombre, correo, moneda, formato_fecha,
  activo, configurada, razon_social,nit,matricula_mercantil,domicilio,ciudad,departamento,representante_legal,telefono,correo_datos,sitio_web, fecha_creacion, fecha_modificacion
`;

async function listar() {
  const { rows } = await pool.query(`
    SELECT ${campos}
    FROM empresa.empresa
    ORDER BY id DESC
  `);
  return rows;
}

async function buscar(id) {
  const { rows } = await pool.query(`
    SELECT ${campos}
    FROM empresa.empresa
    WHERE id = $1
  `, [id]);
  return rows[0];
}

async function crear({ nombre, correo, moneda, formato_fecha, perfil }) {
  const { rows } = await pool.query(`
    INSERT INTO empresa.empresa (nombre, correo, moneda, formato_fecha,razon_social,nit,matricula_mercantil,domicilio,ciudad,departamento,representante_legal,telefono,correo_datos,sitio_web)
    VALUES ($1,$2,$3,$4,COALESCE($5::jsonb->>'razon_social',''),COALESCE($5::jsonb->>'nit',''),COALESCE($5::jsonb->>'matricula_mercantil',''),COALESCE($5::jsonb->>'domicilio',''),COALESCE($5::jsonb->>'ciudad',''),COALESCE($5::jsonb->>'departamento',''),COALESCE($5::jsonb->>'representante_legal',''),COALESCE($5::jsonb->>'telefono',''),COALESCE($5::jsonb->>'correo_datos',''),COALESCE($5::jsonb->>'sitio_web',''))
    RETURNING ${campos}
  `, [nombre, correo, moneda, formato_fecha,perfil?JSON.stringify(perfil):null]);
  return rows[0];
}

async function actualizar(id, { nombre, correo, moneda, formato_fecha, perfil }) {
  const { rows } = await pool.query(`
    UPDATE empresa.empresa
    SET nombre = $1, correo = $2, moneda = $3, formato_fecha = $4, configurada = configurada OR $6::jsonb IS NOT NULL,
    razon_social=COALESCE($6::jsonb->>'razon_social',razon_social),
    nit=COALESCE($6::jsonb->>'nit',nit),matricula_mercantil=COALESCE($6::jsonb->>'matricula_mercantil',matricula_mercantil),
    domicilio=COALESCE($6::jsonb->>'domicilio',domicilio),ciudad=COALESCE($6::jsonb->>'ciudad',ciudad),
    departamento=COALESCE($6::jsonb->>'departamento',departamento),representante_legal=COALESCE($6::jsonb->>'representante_legal',representante_legal),
    telefono=COALESCE($6::jsonb->>'telefono',telefono),correo_datos=COALESCE($6::jsonb->>'correo_datos',correo_datos),sitio_web=COALESCE($6::jsonb->>'sitio_web',sitio_web)
    WHERE id = $5
    RETURNING ${campos}
  `, [nombre, correo, moneda, formato_fecha, id, perfil?JSON.stringify(perfil):null]);
  return rows[0];
}

async function desactivar(id) {
  const { rowCount } = await pool.query(`
    UPDATE empresa.empresa
    SET activo = false
    WHERE id = $1 AND activo
  `, [id]);
  return rowCount === 1;
}

module.exports = { listar, buscar, crear, actualizar, desactivar };