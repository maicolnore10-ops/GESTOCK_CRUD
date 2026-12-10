require('dotenv').config({ quiet: true });

const express = require('express');
const pool = require('./src/data/postgres');

const app = express();
const puerto = Number(process.env.PORT || 8082);

app.use(express.json());
app.use('/v1', require('./src/middlewares/acceso-interno'));
app.use('/v1',(req,res,next)=>{
 const usuario=Buffer.from(req.get('X-Gestock-Usuario')||'', 'base64').toString('utf8').slice(0,200).replace(/\0/g,'');
 pool.scope.run({empresa:0,usuario},next);
});

app.get('/health', async (_req, res) => {
  try {
    await pool.query('SELECT id FROM inventario.producto LIMIT 0');
    res.status(200).json({
      Success: true,
      Status: 200,
      Message: 'CRUD conectado a PostgreSQL',
    });
  } catch (error) {
    console.error('No se pudo consultar inventario.producto:', error.message);
    res.status(503).json({
      Success: false,
      Status: 503,
      Message: 'No se pudo consultar la base de datos',
    });
  }
});

// Las rutas de empresa tienen un prefijo distinto: una versión antigua del CRUD no puede
// confundir una solicitud de empresa con un acceso global.
const tenant = express.Router();
tenant.use((req,res,next)=>{
  const id=Number(req.get('X-Gestock-Empresa'));
  if(!Number.isSafeInteger(id)||id<=0||id>2147483647) return res.status(403).json({Success:false,Status:403,Message:'Ámbito requerido'});
  pool.scope.run({empresa:id,usuario:pool.scope.getStore()?.usuario||""},next);
});
tenant.use('/productos',require('./src/routes/productos.routes'));
tenant.use('/productos',require('./src/controllers/productos.controller').manejarError);
const bodegasTenant=require('./src/routes/bodegas.routes');
tenant.use('/bodega',bodegasTenant.router,bodegasTenant.manejarError);
const empresasTenant=require('./src/routes/empresas.routes');
tenant.use('/empresas',(req,res,next)=>{
  if(!['GET','PUT'].includes(req.method))return res.status(403).json({Success:false,Status:403,Message:'Solo se administra la empresa propia'});
  next();
},empresasTenant.router,empresasTenant.manejarError);
tenant.use('/movimientos',require('./src/routes/movimientos.routes'));
tenant.use('/panel',require('./src/routes/panel.routes'));
tenant.use('/',require('./src/routes/catalogos.routes'));
tenant.use((_req,res)=>res.status(404).json({Success:false,Status:404,Message:'Ruta no disponible'}));
app.use('/v1/tenant',tenant);

app.use('/v1/productos', require('./src/routes/productos.routes'));
const bodegas = require('./src/routes/bodegas.routes');
app.use('/v1/bodega', bodegas.router);
app.use('/v1/bodega', bodegas.manejarError);
app.use('/v1', require('./src/routes/catalogos.routes'));
app.use('/v1/productos', require('./src/controllers/productos.controller').manejarError);

const empresas = require('./src/routes/empresas.routes');
app.use('/v1/empresas', empresas.router);
app.use('/v1/empresas', empresas.manejarError);

<<<<<<< HEAD
app.use('/v1/movimientos', require('./src/routes/movimientos.routes'));
app.use('/v1/panel', require('./src/routes/panel.routes'));
=======
app.use('/v1/panel', require('./src/routes/panel.routes'));
 feature/nore
app.use('/v1/movimientos', require('./src/routes/movimientos.routes'));


const mantenimientosRoutes = require('./src/routes/mantenimientos.routes');
>>>>>>> b52642c192e32e545c0da0c226ea162244da0b0c


app.listen(puerto, '127.0.0.1', (error) => {
  if (error) {
    console.error('No se pudo iniciar el CRUD:', error.message);
    process.exitCode = 1;
    return;
  }

  console.log(`GESTOCK_CRUD escuchando en http://127.0.0.1:${puerto}`);
});