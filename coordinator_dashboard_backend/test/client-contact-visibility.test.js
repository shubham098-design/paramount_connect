const test = require('node:test');
const assert = require('node:assert/strict');

process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/visibility-test';
process.env.JWT_ACCESS_SECRET = 'test-access-secret-for-client-visibility';
process.env.JWT_REFRESH_SECRET = 'test-refresh-secret-for-client-visibility';
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const User = require('../Models/user.model');
const Settings = require('../Models/settings.model');
const DirectDeal = require('../Models/direct-deal.model');
const AuditLog = require('../Models/audit.model');
const coordinatorController = require('../Controllers/coordinator.controller');
const clientsController = require('../Controllers/clients.controller');

const legacyClient = {
  _id: 'legacy-client-id',
  user: {
    _id: 'client-user-id',
    mobile: '+919999999999',
    email: 'legacy@example.com'
  },
  contactPrivacy: true,
  toObject() {
    return {
      _id: this._id,
      user: this.user._id,
      contactPrivacy: this.contactPrivacy
    };
  }
};

function listQuery(items) {
  return {
    populate() {
      return this;
    },
    sort() {
      return this;
    },
    skip() {
      return this;
    },
    limit() {
      return Promise.resolve(items);
    }
  };
}

async function callController(handler, request = {}) {
  return new Promise((resolve, reject) => {
    const response = {
      status() {
        return this;
      },
      json(body) {
        resolve(body);
        return this;
      }
    };
    handler(
      {
        user: { _id: 'user-id', role: 'coordinator' },
        query: {},
        params: {},
        body: {},
        ...request
      },
      response,
      reject
    );
  });
}

test('coordinator client list returns contacts when privacy is enabled', async (t) => {
  const originalCoordinatorFindOne = Coordinator.findOne;
  const originalClientFind = Client.find;
  const originalClientCountDocuments = Client.countDocuments;
  t.after(() => {
    Coordinator.findOne = originalCoordinatorFindOne;
    Client.find = originalClientFind;
    Client.countDocuments = originalClientCountDocuments;
  });

  Coordinator.findOne = () => ({
    populate: async () => ({ _id: 'coordinator-id' })
  });
  Client.find = () => listQuery([legacyClient]);
  Client.countDocuments = async () => 1;

  const response = await callController(coordinatorController.listClients);

  assert.equal(response.data.items[0].contactPrivacy, true);
  assert.equal(response.data.items[0].mobile, legacyClient.user.mobile);
  assert.equal(response.data.items[0].email, legacyClient.user.email);
});

test('client update saves mobile and email to both client and user records', async (t) => {
  const originals = {
    coordinatorFindOne: Coordinator.findOne,
    clientFindOne: Client.findOne,
    userFindById: User.findById,
    settingsFindOne: Settings.findOne,
    directDealExists: DirectDeal.exists,
    auditCreate: AuditLog.create
  };
  t.after(() => {
    Coordinator.findOne = originals.coordinatorFindOne;
    Client.findOne = originals.clientFindOne;
    User.findById = originals.userFindById;
    Settings.findOne = originals.settingsFindOne;
    DirectDeal.exists = originals.directDealExists;
    AuditLog.create = originals.auditCreate;
  });

  const userRecord = {
    mobile: '+911111111111',
    email: 'old@example.com',
    async save() {}
  };
  const clientRecord = {
    user: 'client-user-id',
    name: 'Test Client',
    mobile: userRecord.mobile,
    email: userRecord.email,
    contactPrivacy: true,
    async save() {},
    async populate() {
      this.user = userRecord;
      return this;
    },
    toObject() {
      return {
        _id: 'client-id',
        user: typeof this.user === 'object' ? this.user._id : this.user,
        mobile: this.mobile,
        email: this.email,
        contactPrivacy: this.contactPrivacy
      };
    }
  };

  Coordinator.findOne = async () => ({ _id: 'coordinator-id' });
  Client.findOne = async () => clientRecord;
  User.findById = async () => userRecord;
  Settings.findOne = async () => null;
  DirectDeal.exists = async () => null;
  AuditLog.create = async () => {};

  const response = await callController(clientsController.update, {
    params: { id: 'client-id' },
    body: {
      mobile: '9876543210',
      email: ' CLIENT@Example.COM '
    }
  });

  assert.equal(userRecord.mobile, '9876543210');
  assert.equal(userRecord.email, 'client@example.com');
  assert.equal(clientRecord.mobile, userRecord.mobile);
  assert.equal(clientRecord.email, userRecord.email);
  assert.equal(response.data.client.mobile, userRecord.mobile);
  assert.equal(response.data.client.email, userRecord.email);
});

test('client list returns contacts when privacy is enabled', async (t) => {
  const originalCoordinatorFindOne = Coordinator.findOne;
  const originalClientFind = Client.find;
  const originalClientCountDocuments = Client.countDocuments;
  t.after(() => {
    Coordinator.findOne = originalCoordinatorFindOne;
    Client.find = originalClientFind;
    Client.countDocuments = originalClientCountDocuments;
  });

  Coordinator.findOne = async () => ({ _id: 'coordinator-id' });
  Client.find = () => listQuery([legacyClient]);
  Client.countDocuments = async () => 1;

  const response = await callController(clientsController.list);

  assert.equal(response.data.items[0].contactPrivacy, true);
  assert.equal(response.data.items[0].mobile, legacyClient.user.mobile);
  assert.equal(response.data.items[0].email, legacyClient.user.email);
});

test('client details returns contacts from the linked user record', async (t) => {
  const originalCoordinatorFindOne = Coordinator.findOne;
  const originalClientFindOne = Client.findOne;
  t.after(() => {
    Coordinator.findOne = originalCoordinatorFindOne;
    Client.findOne = originalClientFindOne;
  });

  Coordinator.findOne = async () => ({ _id: 'coordinator-id' });
  Client.findOne = () => ({
    populate: async () => legacyClient
  });

  const response = await callController(clientsController.get, {
    params: { id: 'legacy-client-id' }
  });

  assert.equal(response.data.client.mobile, legacyClient.user.mobile);
  assert.equal(response.data.client.email, legacyClient.user.email);
});
