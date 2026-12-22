const router = require('express').Router();
const controller = require('../Controllers/coordinator.controller');
const validate = require('../Middleware/validate');
const auth = require('../Middleware/auth');
const role = require('../Middleware/role');
const upload = require('../Middleware/upload');
const schemas = require('../Validations/coordinator.validation');

router.use(auth, role('coordinator'));
router.get('/dashboard', controller.dashboard);
router.get('/id-card', controller.idCard);
router.get('/profile', controller.profile);
router.patch('/profile', validate({ body: schemas.profileUpdate }), controller.updateProfile);
router.get('/profile/photo', controller.profilePhotoFile);
router.post('/profile/photo', upload.image.single('file'), controller.updateProfilePhoto);
router.delete('/profile/photo', controller.removeProfilePhoto);
router.get('/scope', controller.scope);
router.patch('/location', validate({ body: schemas.location }), controller.updateLocation);
router.post(
  '/live-location/start',
  validate({ body: schemas.liveLocationStart }),
  controller.startLiveLocation
);
router.post(
  '/live-location/update',
  validate({ body: schemas.location }),
  controller.updateLiveLocation
);
router.post('/live-location/stop', controller.stopLiveLocation);
router.get('/documents', controller.documents);
router.post('/documents/:type', validate({ params: schemas.type }), upload.document.single('file'), controller.uploadDocument);
router.get('/documents/:type/file', validate({ params: schemas.type }), controller.documentFile);
router.get('/media', controller.media);
router.post('/media', upload.single('file'), controller.uploadMedia);
router.get('/media/:id/file', validate({ params: schemas.paramsId }), controller.mediaFile);
router.get('/credentials', controller.credentials);
router.get('/credentials/:key/file', validate({ params: schemas.credentialKey }), controller.credentialFile);
router.post('/share-requests', validate({ body: schemas.shareRequest }), controller.createShareRequest);
router.get('/share-requests', validate({ query: schemas.pagination }), controller.shareRequests);
router.get('/share-requests/events', controller.shareRequestsEvents);
router.get('/clients', validate({ query: schemas.pagination }), controller.listClients);

module.exports = router;
