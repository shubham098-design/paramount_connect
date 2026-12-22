const test = require('node:test');
const assert = require('node:assert/strict');
const errorHandler = require('../Middleware/errorHandler');

test('unexpected server errors do not expose technical details', () => {
  const originalConsoleError = console.error;
  console.error = () => {};
  try {
    const response = {
      status(statusCode) {
        this.statusCode = statusCode;
        return this;
      },
      json(body) {
        return { statusCode: this.statusCode, body };
      }
    };
    const error = new Error('MongoServerSelectionError: internal-host:27017');
    error.code = 'ECONNREFUSED';
    const result = errorHandler(error, {}, response, () => {});

    assert.equal(result.statusCode, 500);
    assert.deepEqual(result.body, {
      success: false,
      message: 'Something went wrong on our end. Please try again later.',
      code: 'INTERNAL_ERROR'
    });
  } finally {
    console.error = originalConsoleError;
  }
});
