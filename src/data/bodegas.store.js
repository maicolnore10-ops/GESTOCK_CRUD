const pool = require('./postgres');

const campos = `
  id AS id_bodega, codigo, nombre, direccion, ciudad, telefono,
  responsable, capacidad AS capacidad_maxima, activo,
  fecha_creacion, fecha_modificacion, id_empresa
`;

async function listar() {
  const { rows } = await pool.query(`
    SELECT ${campos} FROM inventario.bodega ORDER BY id
  `);
  return rows;
}

async function buscar(id) {
  const { rows } = await pool.query(`
    SELECT ${campos} FROM inventario.bodega WHERE id = $1
  `, [id]);
  return rows[0];
}

function valores(bodega) {
  return [
    bodega.nombre, bodega.direccion, bodega.ciudad,
    bodega.telefono, bodega.responsable, bodega.capacidad_maxima, bodega.id_empresa ?? null,
  ];
}

async function crear(bodega) {
  const { rows } = await pool.query(`
    INSERT INTO inventario.bodega
      (nombre, direccion, ciudad, telefono, responsable, capacidad, id_empresa)
    SELECT $1,$2,$3,$4,$5,$6,id FROM empresa.empresa WHERE id=$7 AND activo
    RETURNING ${campos}
  `, valores(bodega));
  return rows[0];
}

async function actualizar(id, bodega) {
  const { rows } = await pool.query(`
    UPDATE inventario.bodega
    SET nombre = $1, direccion = $2, ciudad = $3,
        telefono = $4, responsable = $5, capacidad = $6, id_empresa = COALESCE($7, id_empresa)
    WHERE id = $8 AND ($7::integer IS NULL OR id_empresa=$7 OR EXISTS (SELECT 1 FROM empresa.empresa WHERE id=$7 AND activo))
    RETURNING ${campos}
  `, [...valores(bodega), id]);
  return rows[0];
}

async function desactivar(id) {
  const resultado = await pool.query(`
    UPDATE inventario.bodega
    SET activo = false
    WHERE id = $1 AND activo
    RETURNING id
  `, [id]);
  return resultado.rowCount === 1;
}

async function empresas() {
  const {rows}=await pool.query('SELECT id,nombre,activo FROM empresa.empresa ORDER BY nombre,id');
  return rows;
}
module.exports = { listar, buscar, crear, actualizar, desactivar, empresas };