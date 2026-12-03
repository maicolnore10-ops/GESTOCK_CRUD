const { timingSafeEqual } = require('node:crypto');

// El navegador y los usuarios llaman al MID; el CRUD no es una API pública.
module.exports = function accesoInterno(req, res, next) {
  const clave = process.env.GESTOCK_INTERNAL_KEY || '';
  if (clave.length < 32) return res.status(503).json({ Success: false, Status: 503, Message: 'Acceso interno sin configurar' });
  const recibida = Buffer.from(req.get('X-Gestock-Internal') || '', 'utf8');
  const esperada = Buffer.from(clave, 'utf8');
  if (recibida.length !== esperada.length || !timingSafeEqual(recibida, esperada)) {
    return res.status(403).json({ Success: false, Status: 403, Message: 'Acceso exclusivo del MID' });
  }
  next();
};
