process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/coordinator-client-create-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const User = require('../Models/user.model');
const Settings = require('../Models/settings.model');
const AuditLog = require('../Models/audit.model');
const directDealService = require('../Services/directDeal.service');
const controller = require('../Controllers/clients.controller');

test('coordinator client creation saves a profile without creating login credentials', async (t) => {
  const originals = {
    coordinatorFindOne: Coordinator.findOne,
    clientCreate: Client.create,
    userCreate: User.create,
    settingsFindOne: Settings.findOne,
    auditCreate: AuditLog.create,
    directDealCheck: directDealService.check
  };
  let savedClient;
  t.after(() => {
    Coordinator.findOne = originals.coordinatorFindOne;
    Client.create = originals.clientCreate;
    User.create = originals.userCreate;
    Settings.findOne = originals.settingsFindOne;
    AuditLog.create = originals.auditCreate;
    directDealService.check = originals.directDealCheck;
  });

  Coordinator.findOne = async () => ({
    _id: 'coordinator-id',
    coordinatorCode: 'COORD1234'
  });
  Settings.findOne = async () => ({ conferenceCallDays: 15 });
  User.create = async () => {
    assert.fail('coordinator client creation must not create a login account');
  };
  Client.create = async (value) => {
    savedClient = {
      ...value,
      _id: 'client-profile-id',
      toObject() {
        return { ...this };
      },
      save: async () => {}
    };
    return savedClient;
  };
  directDealService.check = async () => ({
    status: 'clear',
    reason: null,
    incentiveReduced: false
  });
  AuditLog.create = async () => {};

  const result = await new Promise((resolve, reject) => {
    controller.create(
      {
        user: { _id: 'coordinator-user-id', role: 'coordinator' },
        ip: '127.0.0.1',
        body: {
          name: 'Existing Client',
          city: 'Delhi',
          proposalCity: 'Mumbai',
          proposalLocation: 'Maharashtra',
          proposalType: 'Consultation',
          mobile: '9876543210',
          email: 'owner@example.com'
        }
      },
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
  assert.equal(savedClient.coordinator, 'coordinator-id');
  assert.equal(savedClient.mobile, '9876543210');
  assert.equal(savedClient.email, 'owner@example.com');
  assert.equal(savedClient.user, undefined);
  assert.deepEqual(Object.keys(result.body.data), ['client']);
});

test('coordinator can update contact details before a client creates an account', async (t) => {
  const originals = {
    coordinatorFindOne: Coordinator.findOne,
    clientFindOne: Client.findOne,
    userFindById: User.findById,
    auditCreate: AuditLog.create,
    directDealCheck: directDealService.check
  };
  const client = {
    _id: 'client-profile-id',
    coordinator: 'coordinator-id',
    name: 'Existing Client',
    city: 'Delhi',
    mobile: '9876543210',
    email: 'owner@example.com',
    save: async () => {},
    populate: async () => client,
    toObject() {
      return { ...this };
    }
  };
  t.after(() => {
    Coordinator.findOne = originals.coordinatorFindOne;
    Client.findOne = originals.clientFindOne;
    User.findById = originals.userFindById;
    AuditLog.create = originals.auditCreate;
    directDealService.check = originals.directDealCheck;
  });

  Coordinator.findOne = async () => ({ _id: 'coordinator-id' });
  Client.findOne = async () => client;
  User.findById = async () => {
    assert.fail('an unlinked client profile has no user account to update');
  };
  directDealService.check = async () => ({
    status: 'clear',
    reason: null,
    incentiveReduced: false
  });
  AuditLog.create = async () => {};

  const result = await new Promise((resolve, reject) => {
    controller.update(
      {
        user: { _id: 'coordinator-user-id', role: 'coordinator' },
        ip: '127.0.0.1',
        params: { id: 'client-profile-id' },
        body: { mobile: '9876543211', email: 'new@example.com' }
      },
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

  assert.equal(result.statusCode, 200);
  assert.equal(result.body.data.client.mobile, '9876543211');
  assert.equal(result.body.data.client.email, 'new@example.com');
});
