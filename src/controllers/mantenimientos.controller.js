const store = require('../data/mantenimientos.store');

async function listarMantenimientos(req, res, next) {
  try {
    const data = await store.getAllMantenimientos();
    res.json(data);
  } catch (err) {
    next(err);
  }
}

async function crearMantenimiento(req, res, next) {
  try {
    const { equipo, tipo, fecha, estado } = req.body;
    if (!equipo || !fecha) {
      return res.status(400).json({ message: 'equipo y fecha son obligatorios' });
    }
    const creado = await store.createMantenimiento({ equipo, tipo, fecha, estado });
    res.status(201).json(creado);
  } catch (err) {
    next(err);
  }
}

async function actualizarMantenimiento(req, res, next) {
  try {
    const id = Number(req.params.id);
    const actualizado = await store.updateMantenimiento(id, req.body);
    if (!actualizado) {
      return res.status(404).json({ message: 'Mantenimiento no encontrado' });
    }
    res.json(actualizado);
  } catch (err) {
    next(err);
  }
}

async function eliminarMantenimiento(req, res, next) {
  try {
    const id = Number(req.params.id);
    const eliminado = await store.deleteMantenimiento(id);
    if (!eliminado) {
      return res.status(404).json({ message: 'Mantenimiento no encontrado' });
    }
    res.status(204).send();
  } catch (err) {
    next(err);
  }
}

module.exports = {
  listarMantenimientos,
  crearMantenimiento,
  actualizarMantenimiento,
  eliminarMantenimiento,
};