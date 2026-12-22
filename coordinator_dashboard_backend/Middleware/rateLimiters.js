const rateLimit = require('express-rate-limit');

const createLimiter = (max, message, options = {}) => rateLimit({
  windowMs: 15 * 60 * 1000,
  limit: max,
  standardHeaders: 'draft-7',
  legacyHeaders: false,
  message: { success: false, message, code: 'RATE_LIMITED' },
  ...options
});

module.exports = {
  globalLimiter: createLimiter(1800, 'Too many requests', {
    skip: (req) => req.path.endsWith('/auth/register/media')
  }),
  registrationMediaLimiter: createLimiter(
    25000,
    'Too many coordinator media uploads'
  ),
  loginLimiter: createLimiter(10, 'Too many login attempts'),
  passwordResetLimiter: createLimiter(5, 'Too many password reset attempts'),
  registrationLimiter: createLimiter(5, 'Too many registration or OTP requests')
};
