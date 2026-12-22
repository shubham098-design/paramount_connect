process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/client-self-service-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Client = require('../Models/client.model');
const ShareRequest = require('../Models/share-request.model');
const CompanyCredential = require('../Models/company-credential.model');
const AuditLog = require('../Models/audit.model');
const controller = require('../Controllers/client-portal.controller');

test('independent client requests a shareable company item without a coordinator', async (t) => {
  const originals = {
    clientFindOne: Client.findOne,
    credentialFind: CompanyCredential.find,
    shareExists: ShareRequest.exists,
    shareCreate: ShareRequest.create,
    auditCreate: AuditLog.create
  };
  let createdRequest;
  t.after(() => {
    Client.findOne = originals.clientFindOne;
    CompanyCredential.find = originals.credentialFind;
    ShareRequest.exists = originals.shareExists;
    ShareRequest.create = originals.shareCreate;
    AuditLog.create = originals.auditCreate;
  });

  Client.findOne = () => ({
    populate: async () => ({ _id: 'client-id', coordinator: null })
  });
  CompanyCredential.find = () => ({
    select: async () => [{ key: 'gst' }]
  });
  ShareRequest.exists = async () => false;
  ShareRequest.create = async (value) => {
    createdRequest = value;
    return { ...value, _id: 'share-request-id' };
  };
  AuditLog.create = async () => {};

  const result = await new Promise((resolve, reject) => {
    controller.createShareRequest(
      { user: { _id: 'client-user-id' }, body: { items: ['gst'] } },
      {
        status(code) {
          this.statusCode = code;
          return this;
        },
        json(body) {
          resolve({ statusCode: this.statusCode, body });
        }
      },
      reject
    );
  });

  assert.equal(result.statusCode, 201);
  assert.equal(createdRequest.client, 'client-id');
  assert.equal(createdRequest.coordinator, undefined);
  assert.deepEqual(createdRequest.items, ['gst']);
  assert.equal(result.body.data.request._id, 'share-request-id');
});
