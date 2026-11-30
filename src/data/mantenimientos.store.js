const pool = require('./postgres');

async function getAllMantenimientos() {
  const result = await pool.query(
    'SELECT id, equipo, tipo, fecha, estado FROM mantenimientos ORDER BY id DESC'
  );
  return result.rows;
}

async function createMantenimiento({ equipo, tipo, fecha, estado = 'Pendiente' }) {
  const result = await pool.query(
    `INSERT INTO mantenimientos (equipo, tipo, fecha, estado)
     VALUES ($1, $2, $3, $4)
     RETURNING id, equipo, tipo, fecha, estado`,
    [equipo, tipo, fecha, estado]
  );
  return result.rows[0];
}

async function updateMantenimiento(id, { equipo, tipo, fecha, estado }) {
  const result = await pool.query(
    `UPDATE mantenimientos
     SET equipo = $1, tipo = $2, fecha = $3, estado = $4
     WHERE id = $5
     RETURNING id, equipo, tipo, fecha, estado`,
    [equipo, tipo, fecha, estado, id]
  );
  return result.rows[0] || null;
}

async function deleteMantenimiento(id) {
  const result = await pool.query(
    'DELETE FROM mantenimientos WHERE id = $1 RETURNING id',
    [id]
  );
  return result.rowCount > 0;
}

module.exports = {
  getAllMantenimientos,
  createMantenimiento,
  updateMantenimiento,
  deleteMantenimiento,
};