const router = require('express').Router();
const controller = require('../Controllers/client-portal.controller');
const auth = require('../Middleware/auth');
const role = require('../Middleware/role');
const validate = require('../Middleware/validate');
const schemas = require('../Validations/client-portal.validation');
const upload = require('../Middleware/upload');

router.use(auth, role('client'));
router.get('/home', controller.home);
router.get('/profile', controller.profile);
router.patch('/profile', validate({ body: schemas.profileUpdate }), controller.updateProfile);
router.get('/profile/photo', controller.profilePhotoFile);
router.post('/profile/photo', upload.image.single('file'), controller.updateProfilePhoto);
router.delete('/profile/photo', controller.removeProfilePhoto);
router.post('/live-location/start', validate({ body: schemas.liveLocationStart }), controller.startLiveLocation);
router.post('/live-location/update', validate({ body: schemas.location }), controller.updateLiveLocation);
router.post('/live-location/stop', controller.stopLiveLocation);
router.get('/proposal', controller.proposal);
router.post('/call-slot-request', controller.requestCallSlot);
router.get('/shared-documents', controller.sharedDocuments);
router.get('/shared-documents/:key/file', controller.sharedDocumentFile);
router.get('/company-credentials', controller.companyCredentials);
router.post('/share-requests', validate({ body: schemas.shareRequest }), controller.createShareRequest);

module.exports = router;
