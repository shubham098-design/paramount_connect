const test = require('node:test');
const assert = require('node:assert/strict');
const { normalizePhone } = require('../Utils/phone');
const pagination = require('../Utils/pagination');
const { maskValue } = require('../Utils/mask');
const { coordinatorUserIdBase } = require('../Services/idGenerator.service');

test('phone normalization accepts India prefixes and rejects malformed numbers', () => {
  assert.equal(normalizePhone('+91 98765 43210'), '9876543210');
  assert.equal(normalizePhone('09876543210'), '9876543210');
  assert.equal(normalizePhone('1234'), null);
});

test('pagination applies defaults and caps page size', () => {
  assert.deepEqual(pagination({}), { page: 1, limit: 20, skip: 0 });
  assert.deepEqual(pagination({ page: '3', limit: '1000' }), {
    page: 3,
    limit: 100,
    skip: 200
  });
});

test('sensitive values are masked before returning to coordinator clients', () => {
  assert.equal(maskValue('gst', '27ABCDE1234F1Z5'), '27XXXXXXXXXF1Z5');
});

test('coordinator login IDs are memorable and derived from name and mobile', () => {
  assert.equal(coordinatorUserIdBase('Shubh Sharma', '9876543210'), 'shubh-sharma-3210');
  assert.equal(coordinatorUserIdBase('名', '9876543210'), 'coordinator-3210');
});
