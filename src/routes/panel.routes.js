const { Router } = require('express');
const pool = require('../data/postgres');

const router = Router();

router.get('/actividad', async (req, res) => {
  const empresa = req.query.empresa_id === undefined ? 0 : Number(req.query.empresa_id);
  const bodega = req.query.bodega_id === undefined ? 0 : Number(req.query.bodega_id);
  if (![empresa,bodega].every(v=>Number.isInteger(v)&&v>=0&&v<=2147483647)) return res.status(400).json({Success:false,Status:400,Message:"Filtro inválido"});
  try {
    const { rows } = await pool.query(`
      SELECT
        (SELECT count(*)::integer
         FROM seguridad.usuario
         WHERE activo) AS usuarios_activos,
        COALESCE((
          SELECT json_agg(m ORDER BY m.fecha DESC, m.id DESC)
          FROM (
            SELECT m.id, m.id_producto, m.tipo, m.cantidad, m.fecha, m.responsable, COALESCE(m.nombre_producto,p.nombre) AS producto
            FROM inventario.movimiento m JOIN inventario.producto p ON p.id=m.id_producto
            LEFT JOIN inventario.bodega b ON b.id=m.id_bodega
            WHERE m.activo AND (($1::integer=0 AND $2::integer=0) OR (b.activo AND ($1=0 OR b.id_empresa=$1) AND ($2=0 OR b.id=$2)))
            ORDER BY m.fecha DESC, m.id DESC
            LIMIT 5
          ) AS m
        ), '[]'::json) AS ultimos_movimientos
    `,[empresa,bodega]);

    return res.status(200).json({
      Success: true,
      Status: 200,
      Message: 'Actividad del panel obtenida con éxito',
      Data: rows[0],
    });
  } catch (error) {
    console.error('Error al consultar actividad del Panel:', error.code ?? error.name);
    return res.status(500).json({
      Success: false,
      Status: 500,
      Message: 'No se pudo consultar la actividad del panel',
    });
  }
});

module.exports = router;
