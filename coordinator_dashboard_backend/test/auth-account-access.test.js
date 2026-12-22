process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-auth-account-access-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const User = require('../Models/user.model');
const env = require('../Config/env');
const auth = require('../Middleware/auth');

function runAuth(userId) {
  const token = jwt.sign({ sub: userId }, env.JWT_ACCESS_SECRET, { expiresIn: '1h' });
  return new Promise((resolve) => {
    auth(
      { headers: { authorization: `Bearer ${token}` }, path: '/test' },
      {},
      (error) => resolve(error || null)
    );
  });
}

test('disabled account responses are distinguishable from expired tokens', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });

  User.findById = async () => ({ status: 'disabled' });
  const error = await runAuth('aaaaaaaaaaaaaaaaaaaaaaaa');

  assert.equal(error.statusCode, 403);
  assert.equal(error.code, 'ACCOUNT_INACTIVE');
});

test('deleted account responses identify the removed account', async (t) => {
  const originalFindById = User.findById;
  t.after(() => {
    User.findById = originalFindById;
  });

  User.findById = async () => null;
  const error = await runAuth('aaaaaaaaaaaaaaaaaaaaaaaa');

  assert.equal(error.statusCode, 401);
  assert.equal(error.code, 'ACCOUNT_DELETED');
});
