const router = require('express').Router();
const controller = require('../Controllers/clients.controller');
const validate = require('../Middleware/validate');
const auth = require('../Middleware/auth');
const role = require('../Middleware/role');
const schemas = require('../Validations/clients.validation');

router.use(auth, role('coordinator'));
router.post('/', validate({ body: schemas.create }), controller.create);
router.get('/', validate({ query: schemas.list }), controller.list);
router.get('/:id', validate({ params: schemas.params }), controller.get);
router.patch('/:id', validate({ params: schemas.params, body: schemas.update }), controller.update);

module.exports = router;
