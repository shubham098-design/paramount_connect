const router = require('express').Router();
const controller = require('../Controllers/auth.controller');
const validate = require('../Middleware/validate');
const auth = require('../Middleware/auth');
const {
  loginLimiter,
  passwordResetLimiter,
  registrationLimiter,
  registrationMediaLimiter
} = require('../Middleware/rateLimiters');
const upload = require('../Middleware/upload');
const schemas = require('../Validations/auth.validation');

router.post('/login', loginLimiter, validate({ body: schemas.login }), controller.login);
router.post('/verify-otp', registrationLimiter, validate({ body: schemas.verifyOtp }), controller.verifyAdminOtp);
router.post(
  '/password-reset/request',
  passwordResetLimiter,
  validate({ body: schemas.passwordResetRequest }),
  controller.requestPasswordReset
);
router.post(
  '/password-reset/complete',
  passwordResetLimiter,
  validate({ body: schemas.passwordResetComplete }),
  controller.completePasswordReset
);
router.post('/refresh', validate({ body: schemas.refresh }), controller.refresh);
router.post('/logout', validate({ body: schemas.logout }), controller.logout);
router.post('/change-password', auth, validate({ body: schemas.changePassword }), controller.changePassword);
router.get('/me', auth, controller.me);
router.post('/client-register', registrationLimiter, validate({ body: schemas.registerClient }), controller.registerClient);
router.get('/client-register/status', validate({ query: schemas.registrationStatus }), controller.clientRegistrationStatus);
router.post('/client-register/complete', registrationLimiter, validate({ body: schemas.completeRegistration }), controller.completeClientRegistration);
router.post('/register/step1', registrationLimiter, validate({ body: schemas.registerStep1 }), controller.registerStep1);
router.get('/register/status', validate({ query: schemas.registrationStatus }), controller.registrationStatus);
router.get('/register/documents', controller.requireRegistrationToken, controller.registrationDocuments);
router.post(
  '/register/documents/:type',
  controller.requireRegistrationToken,
  validate({ params: schemas.registrationDocumentType }),
  upload.document.single('file'),
  controller.uploadRegistrationDocument
);
router.post(
  '/register/media',
  controller.requireRegistrationMediaToken,
  registrationMediaLimiter,
  upload.single('file'),
  controller.uploadRegistrationMedia
);
router.post('/register/complete', registrationLimiter, validate({ body: schemas.completeRegistration }), controller.completeRegistration);

module.exports = router;
