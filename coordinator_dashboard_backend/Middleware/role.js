const AppError = require('../Utils/AppError');

module.exports = (...roles) => (req, _res, next) => {
  if (!req.user || !roles.includes(req.user.role)) {
    return next(new AppError('Access denied', 403, 'FORBIDDEN'));
  }
  return next();
};
