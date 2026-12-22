process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-admin-account-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const User = require('../Models/user.model');
const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const ClientContact = require('../Models/client-contact.model');
const ClientMedia = require('../Models/client-media.model');
const Contact = require('../Models/contact.model');
const Document = require('../Models/document.model');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const ShareRequest = require('../Models/share-request.model');
const ReferralCode = require('../Models/referral.model');
const RefreshToken = require('../Models/refresh-token.model');
const OtpToken = require('../Models/otp-token.model');
const AuditLog = require('../Models/audit.model');
const storage = require('../Services/storage.service');
const accountService = require('../Services/admin-account.service');
const controller = require('../Controllers/admin.controller');

function callHandler(handler, req) {
  return new Promise((resolve, reject) => {
    handler(
      req,
      {
        status(statusCode) {
          this.statusCode = statusCode;
          return this;
        },
        json(body) {
          resolve({ statusCode: this.statusCode, body });
        }
      },
      reject
    );
  });
}

test('disabling a client account revokes its active refresh tokens', async (t) => {
  const originals = {
    clientFindById: Client.findById,
    userFindOne: User.findOne,
    refreshUpdateMany: RefreshToken.updateMany,
    auditCreate: AuditLog.create
  };
  t.after(() => {
    Client.findById = originals.clientFindById;
    User.findOne = originals.userFindOne;
    RefreshToken.updateMany = originals.refreshUpdateMany;
    AuditLog.create = originals.auditCreate;
  });

  const client = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    user: 'bbbbbbbbbbbbbbbbbbbbbbbb',
    referralStatus: 'active'
  };
  const user = {
    _id: client.user,
    role: 'client',
    status: 'active',
    async save() {}
  };
  let tokenFilter;
  Client.findById = async () => client;
  User.findOne = async () => user;
  RefreshToken.updateMany = async (filter) => {
    tokenFilter = filter;
  };
  AuditLog.create = async () => {};

  const response = await callHandler(controller.updateClientAccountStatus, {
    params: { id: client._id },
    body: { status: 'disabled' },
    user: { _id: 'admin-id', role: 'admin' }
  });

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.data.status, 'disabled');
  assert.deepEqual(tokenFilter, {
    user: client.user,
    revokedAt: { $exists: false }
  });
});

test('admin can activate a coordinator login before referral approval', async (t) => {
  const originals = {
    coordinatorFindById: Coordinator.findById,
    userFindOne: User.findOne,
    auditCreate: AuditLog.create
  };
  t.after(() => {
    Coordinator.findById = originals.coordinatorFindById;
    User.findOne = originals.userFindOne;
    AuditLog.create = originals.auditCreate;
  });

  const coordinator = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    user: 'bbbbbbbbbbbbbbbbbbbbbbbb',
    status: 'referral_sent'
  };
  const user = { _id: coordinator.user, status: 'disabled', async save() {} };
  Coordinator.findById = async () => coordinator;
  User.findOne = async () => user;
  AuditLog.create = async () => {};

  const response = await callHandler(controller.updateCoordinatorAccountStatus, {
    params: { id: coordinator._id },
    body: { status: 'active' },
    user: { _id: 'admin-id', role: 'admin' }
  });

  assert.equal(response.statusCode, 200);
  assert.equal(user.status, 'active');
  assert.equal(response.body.data.status, 'active');
});

test('admin can activate a client login before referral approval', async (t) => {
  const originals = {
    clientFindById: Client.findById,
    userFindOne: User.findOne,
    auditCreate: AuditLog.create
  };
  t.after(() => {
    Client.findById = originals.clientFindById;
    User.findOne = originals.userFindOne;
    AuditLog.create = originals.auditCreate;
  });

  const client = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    user: 'bbbbbbbbbbbbbbbbbbbbbbbb',
    referralStatus: 'referral_sent'
  };
  const user = { _id: client.user, status: 'disabled', async save() {} };
  Client.findById = async () => client;
  User.findOne = async () => user;
  AuditLog.create = async () => {};

  const response = await callHandler(controller.updateClientAccountStatus, {
    params: { id: client._id },
    body: { status: 'active' },
    user: { _id: 'admin-id', role: 'admin' }
  });

  assert.equal(response.statusCode, 200);
  assert.equal(user.status, 'active');
  assert.equal(response.body.data.status, 'active');
});

test('deleting a client removes related records and stored files', async (t) => {
  const originals = {
    clientFindById: Client.findById,
    clientMediaFind: ClientMedia.find,
    clientContactDeleteMany: ClientContact.deleteMany,
    clientMediaDeleteMany: ClientMedia.deleteMany,
    shareDeleteMany: ShareRequest.deleteMany,
    referralDeleteMany: ReferralCode.deleteMany,
    refreshDeleteMany: RefreshToken.deleteMany,
    otpDeleteMany: OtpToken.deleteMany,
    userDeleteOne: User.deleteOne,
    clientDeleteOne: Client.deleteOne,
    userUpdateOne: User.updateOne,
    refreshUpdateMany: RefreshToken.updateMany,
    storageDelete: storage.delete
  };
  t.after(() => {
    Client.findById = originals.clientFindById;
    ClientMedia.find = originals.clientMediaFind;
    ClientContact.deleteMany = originals.clientContactDeleteMany;
    ClientMedia.deleteMany = originals.clientMediaDeleteMany;
    ShareRequest.deleteMany = originals.shareDeleteMany;
    ReferralCode.deleteMany = originals.referralDeleteMany;
    RefreshToken.deleteMany = originals.refreshDeleteMany;
    OtpToken.deleteMany = originals.otpDeleteMany;
    User.deleteOne = originals.userDeleteOne;
    Client.deleteOne = originals.clientDeleteOne;
    User.updateOne = originals.userUpdateOne;
    RefreshToken.updateMany = originals.refreshUpdateMany;
    storage.delete = originals.storageDelete;
  });

  const client = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    user: 'bbbbbbbbbbbbbbbbbbbbbbbb',
    referralCode: 'cccccccccccccccccccccccc',
    name: 'Test client',
    profilePhoto: { storageKey: 'profile-photo-key' }
  };
  const deletedCollections = [];
  const removedFiles = [];
  Client.findById = async () => client;
  ClientMedia.find = () => ({
    select: async () => [{ file: { storageKey: 'client-document-key' } }]
  });
  for (const [model, method, name] of [
    [ClientContact, 'deleteMany', 'client-contacts'],
    [ClientMedia, 'deleteMany', 'client-media'],
    [ShareRequest, 'deleteMany', 'share-requests'],
    [ReferralCode, 'deleteMany', 'referrals'],
    [RefreshToken, 'deleteMany', 'refresh-tokens'],
    [OtpToken, 'deleteMany', 'otp-tokens'],
    [User, 'deleteOne', 'user'],
    [Client, 'deleteOne', 'client']
  ]) {
    model[method] = async () => {
      deletedCollections.push(name);
    };
  }
  User.updateOne = async () => {};
  RefreshToken.updateMany = async () => {};
  storage.delete = async (key) => removedFiles.push(key);

  const result = await accountService.deleteClientAccount(client._id);

  assert.equal(result.name, client.name);
  assert.deepEqual(result.storageCleanupWarnings, []);
  assert.deepEqual(deletedCollections, [
    'client-contacts',
    'client-media',
    'share-requests',
    'referrals',
    'refresh-tokens',
    'otp-tokens',
    'user',
    'client'
  ]);
  assert.deepEqual(removedFiles, ['profile-photo-key', 'client-document-key']);
});

test('deleting a coordinator removes its records and unassigns retained clients', async (t) => {
  const originals = {
    coordinatorFindById: Coordinator.findById,
    clientUpdateMany: Client.updateMany,
    documentFind: Document.find,
    mediaFind: CoordinatorMedia.find,
    contactDeleteMany: Contact.deleteMany,
    documentDeleteMany: Document.deleteMany,
    mediaDeleteMany: CoordinatorMedia.deleteMany,
    shareDeleteMany: ShareRequest.deleteMany,
    referralDeleteMany: ReferralCode.deleteMany,
    refreshDeleteMany: RefreshToken.deleteMany,
    otpDeleteMany: OtpToken.deleteMany,
    userDeleteOne: User.deleteOne,
    coordinatorDeleteOne: Coordinator.deleteOne,
    userUpdateOne: User.updateOne,
    refreshUpdateMany: RefreshToken.updateMany,
    storageDelete: storage.delete
  };
  t.after(() => {
    Coordinator.findById = originals.coordinatorFindById;
    Client.updateMany = originals.clientUpdateMany;
    Document.find = originals.documentFind;
    CoordinatorMedia.find = originals.mediaFind;
    Contact.deleteMany = originals.contactDeleteMany;
    Document.deleteMany = originals.documentDeleteMany;
    CoordinatorMedia.deleteMany = originals.mediaDeleteMany;
    ShareRequest.deleteMany = originals.shareDeleteMany;
    ReferralCode.deleteMany = originals.referralDeleteMany;
    RefreshToken.deleteMany = originals.refreshDeleteMany;
    OtpToken.deleteMany = originals.otpDeleteMany;
    User.deleteOne = originals.userDeleteOne;
    Coordinator.deleteOne = originals.coordinatorDeleteOne;
    User.updateOne = originals.userUpdateOne;
    RefreshToken.updateMany = originals.refreshUpdateMany;
    storage.delete = originals.storageDelete;
  });

  const coordinator = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    user: 'bbbbbbbbbbbbbbbbbbbbbbbb',
    referralCode: 'cccccccccccccccccccccccc',
    fullName: 'Test coordinator',
    profilePhoto: { storageKey: 'coordinator-photo-key' }
  };
  const deletedCollections = [];
  const removedFiles = [];
  let unassignFilter;
  let unassignUpdate;
  Coordinator.findById = async () => coordinator;
  Document.find = () => ({ select: async () => [{ file: { storageKey: 'coordinator-document-key' } }] });
  CoordinatorMedia.find = () => ({ select: async () => [{ file: { storageKey: 'coordinator-media-key' } }] });
  Client.updateMany = async (filter, update) => {
    unassignFilter = filter;
    unassignUpdate = update;
  };
  for (const [model, method, name] of [
    [Contact, 'deleteMany', 'contacts'],
    [Document, 'deleteMany', 'documents'],
    [CoordinatorMedia, 'deleteMany', 'media'],
    [ShareRequest, 'deleteMany', 'share-requests'],
    [ReferralCode, 'deleteMany', 'referrals'],
    [RefreshToken, 'deleteMany', 'refresh-tokens'],
    [OtpToken, 'deleteMany', 'otp-tokens'],
    [User, 'deleteOne', 'user'],
    [Coordinator, 'deleteOne', 'coordinator']
  ]) {
    model[method] = async () => {
      deletedCollections.push(name);
    };
  }
  User.updateOne = async () => {};
  RefreshToken.updateMany = async () => {};
  storage.delete = async (key) => removedFiles.push(key);

  const result = await accountService.deleteCoordinatorAccount(coordinator._id);

  assert.equal(result.name, coordinator.fullName);
  assert.deepEqual(unassignFilter, { coordinator: coordinator._id });
  assert.deepEqual(unassignUpdate, { $unset: { coordinator: 1 } });
  assert.deepEqual(deletedCollections, [
    'contacts',
    'documents',
    'media',
    'share-requests',
    'referrals',
    'refresh-tokens',
    'otp-tokens',
    'user',
    'coordinator'
  ]);
  assert.deepEqual(removedFiles, [
    'coordinator-photo-key',
    'coordinator-document-key',
    'coordinator-media-key'
  ]);
});
