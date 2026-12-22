const test = require('node:test');
const assert = require('node:assert/strict');
const { REQUIRED_DOCUMENTS } = require('../Config/constants');
const { getRequiredDocuments } = require('../Services/settings.service');

test('required documents default when settings are missing or empty', () => {
  assert.deepEqual(getRequiredDocuments(null), REQUIRED_DOCUMENTS);
  assert.deepEqual(getRequiredDocuments({ requiredDocuments: [] }), REQUIRED_DOCUMENTS);
});

test('required documents use the configured non-empty list', () => {
  const configured = ['signed_agreement'];
  assert.equal(getRequiredDocuments({ requiredDocuments: configured }), configured);
});
