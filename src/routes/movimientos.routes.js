const { Router } = require('express');
const pool = require('../data/postgres');
const router = Router();
const responder = (res, status, Message, Data) => res.status(status).json({
  Success: status < 400, Status: status, Message, ...(status >= 400 ? { mensaje: Message } : {}), ...(Data === undefined ? {} : { Data }),
});
const campos = `m.id::text AS id, m.fecha, m.tipo, m.cantidad, m.responsable,
  COALESCE(m.codigo_producto,p.codigo) AS sku, COALESCE(m.nombre_producto,p.nombre) AS producto,
  COALESCE(m.bodega_nombre,b.nombre) AS bodega, m.motivo, m.observaciones, m.estado,
  COALESCE(m.origen_destino,'') AS origen_destino`;
const consulta = `SELECT ${campos} FROM inventario.movimiento m
  JOIN inventario.producto p ON p.id=m.id_producto
  JOIN inventario.bodega b ON b.id=p.id_bodega`;

router.get('/', async (_req, res) => {
  const {rows} = await pool.query(consulta + ' WHERE m.activo ORDER BY m.fecha DESC, m.id DESC');
  return responder(res, 200, 'Movimientos obtenidos', rows);
});
router.get('/productos', async (_req, res) => {
  const {rows} = await pool.query(`SELECT p.id, p.codigo, p.nombre, p.stock, b.nombre AS bodega
    FROM inventario.producto p JOIN inventario.bodega b ON b.id=p.id_bodega
    WHERE p.activo AND b.activo ORDER BY p.codigo`);
  return responder(res, 200, 'Productos disponibles', rows);
});
router.post('/', async (req,res) => {
  const d = req.body ?? {};
  const limpio = (v,n) => typeof v === 'string' && v.trim().length <= n ? v.trim() : null;
  const codigo = limpio(d.codigo,120), motivo=limpio(d.motivo,120),
    responsable=limpio(d.responsable,200), observaciones=limpio(d.observaciones ?? '',1000),
    origen=limpio(d.origen_destino ?? '',300);
  if (!codigo || !motivo || !responsable || observaciones===null || origen===null ||
      !['Entrada','Salida'].includes(d.tipo) || !['Validado','Discrepancia'].includes(d.estado) ||
      !Number.isInteger(d.cantidad) || d.cantidad<1 || d.cantidad>2147483647 ||
      typeof d.solicitud_id !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(d.solicitud_id))
    return responder(res,400,'Datos del movimiento inválidos');
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    // Serializa operaciones del mismo producto; el stock y el historial se confirman juntos.
    const {rows:[p]} = await client.query(`SELECT p.id,p.id_bodega,p.nombre,p.codigo,p.stock,p.activo,
      b.nombre AS bodega,b.activo AS bodega_activa FROM inventario.producto p
      JOIN inventario.bodega b ON b.id=p.id_bodega WHERE p.codigo=$1 FOR UPDATE OF p`, [codigo]);
    if (!p) { await client.query('ROLLBACK'); return responder(res,404,'Producto no encontrado'); }
    const {rows:[previo]} = await client.query(consulta+' WHERE m.solicitud_id=$1',[d.solicitud_id]);
    if (previo) {
      await client.query('ROLLBACK');
      if (previo.sku!==codigo || previo.tipo!==d.tipo || previo.cantidad!==d.cantidad ||
          previo.responsable!==responsable || previo.motivo!==motivo || previo.estado!==d.estado ||
          previo.observaciones!==observaciones || previo.origen_destino!==origen)
        return responder(res,409,'La solicitud ya fue utilizada con otros datos');
      return responder(res,200,'Movimiento ya registrado',previo);
    }
    if (!p.activo || !p.bodega_activa) { await client.query('ROLLBACK'); return responder(res,409,'Producto o bodega inactivos'); }
    let stock = p.stock;
    if (d.estado==='Validado') {
      stock += d.tipo==='Entrada' ? d.cantidad : -d.cantidad;
      if (stock<0 || stock>2147483647) { await client.query('ROLLBACK'); return responder(res,409,'Stock insuficiente o cantidad fuera de rango'); }
      await client.query('UPDATE inventario.producto SET stock=$1 WHERE id=$2',[stock,p.id]);
    }
    const {rows:[m]} = await client.query(`INSERT INTO inventario.movimiento
      (id_producto,tipo,cantidad,responsable,origen_destino,motivo,observaciones,estado,codigo_producto,nombre_producto,bodega_nombre,solicitud_id,id_bodega)
      VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13) RETURNING id`,
      [p.id,d.tipo,d.cantidad,responsable,origen,motivo,observaciones,d.estado,p.codigo,p.nombre,p.bodega,d.solicitud_id,p.id_bodega]);
    const {rows:[registro]}=await client.query(consulta+' WHERE m.id=$1',[m.id]);
    await client.query('COMMIT');
    return responder(res,201,'Movimiento registrado con éxito',registro);
  } catch(err) {
    await client.query('ROLLBACK');
    if(err.code==='23505') return responder(res,409,'La solicitud ya se registró; actualiza el historial');
    throw err;
  } finally { client.release(); }
});
router.use((err,req,res,next)=>{
  if(res.headersSent) return next(err);
  console.error('Error en movimientos:',err.code ?? err.name);
  return responder(res,500,'No se pudo completar la operación de movimientos');
});
module.exports=router;
