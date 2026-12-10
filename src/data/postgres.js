const { Pool } = require('pg');
const { AsyncLocalStorage } = require('node:async_hooks');
const pool = new Pool({ connectionTimeoutMillis: 5000 });
const scope = new AsyncLocalStorage();
pool.on('error', error => console.error('Error PostgreSQL:', error.code));
async function activar(client, info) {
  if(info.empresa){
    await client.query('SET LOCAL ROLE gestock_empresa');
    await client.query("SELECT set_config('gestock.empresa_id',$1,true)", [String(info.empresa)]);
  }
  if(info.usuario)await client.query("SELECT set_config('gestock.usuario',$1,true)",[info.usuario]);
}
async function query(...args) {
  const info = scope.getStore();
  if (!info || (!info.empresa && !info.usuario)) return pool.query(...args);
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await activar(client,info);
    const result = await client.query(...args);
    await client.query('COMMIT');
    return result;
  } catch (err) { await client.query('ROLLBACK'); throw err; }
  finally { client.release(); }
}
async function connect() {
  const info = scope.getStore();
  const client = await pool.connect();
  if (!info || (!info.empresa && !info.usuario)) return client;
  let iniciado = false;
  return {
    async query(...args) {
      if (args[0]==='BEGIN') {
        await client.query('BEGIN');
        iniciado=true;
        await activar(client,info);
        return;
      }
      if (args[0]==='ROLLBACK') { iniciado=false; return client.query(...args); }
      if (!iniciado) throw new Error('Transacción de empresa requerida');
      const r=await client.query(...args);
      if(args[0]==='COMMIT') iniciado=false;
      return r;
    },
    release() { client.release(iniciado ? new Error('Transacción no cerrada') : undefined); }
  };
}
module.exports = {query,connect,scope};
