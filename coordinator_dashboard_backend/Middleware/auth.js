const jwt = require('jsonwebtoken');
const User = require('../Models/user.model');
const AppError = require('../Utils/AppError');
const env = require('../Config/env');
const asyncHandler = require('../Utils/asyncHandler');

module.exports = asyncHandler(async (req, _res, next) => {
  const [scheme, token] = String(req.headers.authorization || '').split(' ');
  if (scheme !== 'Bearer' || !token) {
    throw new AppError('Authentication required', 401, 'UNAUTHORIZED');
  }
  let payload;
  try {
    payload = jwt.verify(token, env.JWT_ACCESS_SECRET);
  } catch (_error) {
    throw new AppError('Invalid or expired token', 401, 'INVALID_TOKEN');
  }
  const user = await User.findById(payload.sub);
  if (!user) {
    throw new AppError('This account no longer exists', 401, 'ACCOUNT_DELETED');
  }
  if (user.status !== 'active') {
    throw new AppError('This account was deactivated by an administrator', 403, 'ACCOUNT_INACTIVE');
  }
  req.user = user;
  req.tokenPayload = payload;
  if (user.mustChangePassword && req.path !== '/change-password') {
    throw new AppError('Change your temporary password to continue', 403, 'PASSWORD_CHANGE_REQUIRED');
  }
  next();
});
