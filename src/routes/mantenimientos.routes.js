const express = require('express');
const router = express.Router();
const controller = require('../controllers/mantenimientos.controller');

router.get('/', controller.listarMantenimientos);
router.post('/', controller.crearMantenimiento);
router.put('/:id', controller.actualizarMantenimiento);
router.patch('/:id', controller.actualizarMantenimiento);
router.delete('/:id', controller.eliminarMantenimiento);

module.exports = router;