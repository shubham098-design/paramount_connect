const AppError = require('../Utils/AppError');
const { validationIssueMessage } = require('../Utils/validation-messages');

module.exports = (schemas) => (req, _res, next) => {
  for (const [location, schema] of Object.entries(schemas)) {
    const parsed = schema.safeParse(req[location]);
    if (!parsed.success) {
      return next(new AppError('Please check the information you entered.', 400, 'VALIDATION_ERROR',
        parsed.error.issues.slice(0, 5).map((issue) => ({
          field: issue.path.join('.'),
          message: validationIssueMessage(issue)
        }))));
    }
    req[location] = parsed.data;
  }
  return next();
};
