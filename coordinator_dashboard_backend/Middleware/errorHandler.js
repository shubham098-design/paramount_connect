const { mongooseValidationMessage } = require('../Utils/validation-messages');

module.exports = (error, _req, res, _next) => {
  let statusCode = error.statusCode || error.status || 500;
  let code = error.code || 'INTERNAL_ERROR';
  let message = error.message || 'An unexpected error occurred';
  let errors = error.errors;

  if (error.name === 'ValidationError') {
    statusCode = 400;
    code = 'VALIDATION_ERROR';
    message = 'Please check the information you entered.';
    errors = Object.values(error.errors).slice(0, 5).map((item) => ({
      field: item.path,
      message: mongooseValidationMessage(item)
    }));
  } else if (error.code === 11000) {
    statusCode = 409;
    const key = Object.keys(error.keyPattern || error.keyValue || {})[0];
    if (key === 'mobile') {
      code = 'DUPLICATE_PHONE';
      message = 'This phone number is already registered';
    } else if (key === 'email') {
      code = 'DUPLICATE_EMAIL';
      message = 'This email address is already registered';
    } else {
      code = 'DUPLICATE_RESOURCE';
      message = 'These details are already registered. Please check and try again.';
    }
  } else if (error.name === 'CastError') {
    statusCode = 400;
    code = 'INVALID_ID';
    message = 'This item could not be found. Refresh and try again.';
  } else if (error.name === 'MulterError') {
    statusCode = 400;
    code = error.code === 'LIMIT_FILE_SIZE' ? 'FILE_TOO_LARGE' : 'INVALID_UPLOAD';
    message = error.code === 'LIMIT_FILE_SIZE'
      ? 'The file is larger than 5 MB. Choose a smaller file.'
      : 'The file could not be uploaded. Check it and try again.';
  } else if (error.type === 'entity.too.large') {
    statusCode = 413;
    code = 'PAYLOAD_TOO_LARGE';
    message = 'The submitted information is too large. Reduce it and try again.';
  }

  if (statusCode >= 500) {
    console.error(error);
    code = 'INTERNAL_ERROR';
    message = 'Something went wrong on our end. Please try again later.';
    errors = undefined;
  }
  const body = { success: false, message, code };
  if (errors) body.errors = errors;
  return res.status(statusCode).json(body);
};
