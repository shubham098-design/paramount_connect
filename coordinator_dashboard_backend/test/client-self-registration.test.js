process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/client-self-registration-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const jwt = require('jsonwebtoken');
const User = require('../Models/user.model');
const Client = require('../Models/client.model');
const ClientContact = require('../Models/client-contact.model');
const Settings = require('../Models/settings.model');
const ReferralCode = require('../Models/referral.model');
const AuditLog = require('../Models/audit.model');
const tokens = require('../Services/tokens.service');
const directDealService = require('../Services/directDeal.service');

tokens.passwordHash = async () => 'hashed-password';
tokens.issueTokens = async () => ({
  accessToken: 'access-token',
  refreshToken: 'refresh-token'
});
directDealService.check = async () => ({
  status: 'clear',
  reason: null,
  incentiveReduced: false
});

const controller = require('../Controllers/auth.controller');

test('independent client registration creates a reviewable client and session', async (t) => {
  const originals = {
    userExists: User.exists,
    userFindOne: User.findOne,
    userCreate: User.create,
    userDeleteOne: User.deleteOne,
    clientCreate: Client.create,
    clientFindOne: Client.findOne,
    clientDeleteOne: Client.deleteOne,
    clientContactInsertMany: ClientContact.insertMany,
    clientContactDeleteMany: ClientContact.deleteMany,
    settingsFindOne: Settings.findOne,
    referralFindOne: ReferralCode.findOne,
    auditCreate: AuditLog.create
  };
  let savedUser;
  let savedClient;
  let savedContacts;
  t.after(() => {
    User.exists = originals.userExists;
    User.findOne = originals.userFindOne;
    User.create = originals.userCreate;
    User.deleteOne = originals.userDeleteOne;
    Client.create = originals.clientCreate;
    Client.findOne = originals.clientFindOne;
    Client.deleteOne = originals.clientDeleteOne;
    ClientContact.insertMany = originals.clientContactInsertMany;
    ClientContact.deleteMany = originals.clientContactDeleteMany;
    Settings.findOne = originals.settingsFindOne;
    ReferralCode.findOne = originals.referralFindOne;
    AuditLog.create = originals.auditCreate;
  });

  User.exists = async () => false;
  User.findOne = async () => null;
  User.create = async (value) => {
    savedUser = value;
    return { ...value, _id: 'client-user-id' };
  };
  User.deleteOne = async () => {};
  ClientContact.insertMany = async (records) => {
    savedContacts = records;
  };
  ClientContact.deleteMany = async () => {};
  Settings.findOne = async () => ({
    allowedStates: ['Delhi'],
    conferenceCallDays: 15
  });
  ReferralCode.findOne = async () => ({
    status: 'unused',
    save: async function () { this.status = 'used'; }
  });
  Client.create = async (value) => {
    savedClient = value;
    return {
      ...value,
      _id: 'client-profile-id',
      save: async () => {}
    };
  };
  Client.findOne = async () => null;
  AuditLog.create = async () => {};

  const result = await new Promise((resolve, reject) => {
    controller.registerClient(
      {
        body: {
          name: 'Northwind Traders',
          city: 'Delhi',
          proposalCity: 'Mumbai',
          proposalLocation: 'Maharashtra',
          proposalType: 'Consultation',
          mobile: '9876543210',
          email: 'owner@example.com',
          password: 'secure-password',
          referralCode: 'CLIENT123',
          deviceDataConsent: true,
          location: { latitude: 28.6139, longitude: 77.209 },
          contacts: [{ name: 'Contact One', phone: '+91 9876543211' }]
        },
        get: () => 'test-agent',
        ip: '127.0.0.1'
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
  assert.equal(typeof result.body.data.registrationToken, 'string');
  assert.equal(result.body.data.userId, 'northwind-traders-3210');
  assert.equal(savedUser.userId, 'northwind-traders-3210');
  assert.equal(savedUser.passwordHash, 'hashed-password');
  assert.equal(savedClient.user, 'client-user-id');
  assert.equal(savedClient.coordinator, undefined);
  assert.equal(savedClient.proposalCity, 'Mumbai');
  assert.equal(savedClient.proposalLocation, 'Maharashtra');
  assert.equal(savedClient.proposalType, 'Consultation');
  assert.equal(savedClient.proposalStatus, 'under_review');
  assert.deepEqual(savedClient.lastLocation, {
    latitude: 28.6139,
    longitude: 77.209,
    capturedAt: savedClient.lastLocation.capturedAt
  });
  assert.ok(savedClient.deviceDataConsentAt instanceof Date);
  assert.deepEqual(savedContacts, [{
    client: 'client-profile-id',
    name: 'Contact One',
    phone: '+91 9876543211'
  }]);
  assert.equal(savedClient.directDeal.status, 'clear');
  const mediaToken = result.body.data.registrationMediaToken;
  assert.equal(typeof mediaToken, 'string');
  assert.deepEqual(
    (({ sub, purpose }) => ({ sub, purpose }))(jwt.decode(mediaToken)),
    { sub: 'client-profile-id', purpose: 'client-register-media' }
  );
});

test('independent registration creates a separate client for contact details used by a coordinator', async (t) => {
  const originals = {
    userExists: User.exists,
    userFindOne: User.findOne,
    userCreate: User.create,
    userDeleteOne: User.deleteOne,
    clientCreate: Client.create,
    clientFindOne: Client.findOne,
    clientContactInsertMany: ClientContact.insertMany,
    clientContactDeleteMany: ClientContact.deleteMany,
    settingsFindOne: Settings.findOne,
    auditCreate: AuditLog.create
  };
  const coordinatorClient = {
    _id: 'coordinator-client-id',
    name: 'Existing Client',
    city: 'Delhi',
    mobile: '9876543210',
    email: 'owner@example.com'
  };
  let savedUser;
  let savedClient;
  t.after(() => {
    User.exists = originals.userExists;
    User.findOne = originals.userFindOne;
    User.create = originals.userCreate;
    User.deleteOne = originals.userDeleteOne;
    Client.create = originals.clientCreate;
    Client.findOne = originals.clientFindOne;
    ClientContact.insertMany = originals.clientContactInsertMany;
    ClientContact.deleteMany = originals.clientContactDeleteMany;
    Settings.findOne = originals.settingsFindOne;
    AuditLog.create = originals.auditCreate;
  });

  User.exists = async (query) => {
    if (query.userId) return false;
    assert.equal(query.role, 'client');
    return false;
  };
  User.findOne = async () => null;
  User.create = async (value) => {
    savedUser = value;
    return { ...value, _id: 'client-user-id' };
  };
  User.deleteOne = async () => {};
  Client.findOne = async () => {
    assert.fail('independent registration must not look up or link another profile');
  };
  Client.create = async (value) => {
    savedClient = value;
    return {
      ...value,
      _id: 'independent-client-id',
      save: async () => {}
    };
  };
  ClientContact.insertMany = async () => {};
  ClientContact.deleteMany = async () => {};
  Settings.findOne = async () => ({ conferenceCallDays: 15 });
  AuditLog.create = async () => {};

  const result = await new Promise((resolve, reject) => {
    controller.registerClient(
      {
        body: {
          name: 'Existing Client',
          city: 'Delhi',
          proposalCity: 'Mumbai',
          proposalLocation: 'Maharashtra',
          proposalType: 'Consultation',
          mobile: '9876543210',
          email: 'owner@example.com',
          password: 'secure-password'
        },
        get: () => 'test-agent',
        ip: '127.0.0.1'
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
  assert.equal(result.body.data.client.id, 'independent-client-id');
  assert.notEqual(result.body.data.client.id, coordinatorClient._id);
  assert.equal(savedClient.user, 'client-user-id');
  assert.equal(savedClient.mobile, coordinatorClient.mobile);
  assert.equal(savedClient.email, coordinatorClient.email);
  assert.equal(savedUser.mobile, '9876543210');
  assert.equal(savedUser.email, 'owner@example.com');
});

test('registration rejects details already used for the other role', async (t) => {
  const originals = {
    userFindOne: User.findOne,
    userCreate: User.create,
    settingsFindOne: Settings.findOne
  };
  t.after(() => {
    User.findOne = originals.userFindOne;
    User.create = originals.userCreate;
    Settings.findOne = originals.settingsFindOne;
  });

  User.create = async () => {
    assert.fail('duplicate role registration must stop before creating an account');
  };
  Settings.findOne = async () => ({
    allowedStates: ['Delhi'],
    maxOperatingStates: 4
  });
  User.findOne = async () => ({ role: 'coordinator' });

  const clientRegistrationError = await new Promise((resolve) => {
    controller.registerClient(
      {
        body: {
          name: 'Existing Client',
          city: 'Delhi',
          proposalCity: 'Mumbai',
          proposalLocation: 'Maharashtra',
          proposalType: 'Consultation',
          mobile: '9876543210',
          email: 'owner@example.com',
          password: 'secure-password'
        }
      },
      {},
      resolve
    );
  });

  assert.equal(clientRegistrationError.code, 'ROLE_ALREADY_REGISTERED');
  assert.equal(
    clientRegistrationError.message,
    'You are already registered for the coordinator role.'
  );

  User.findOne = async () => ({ role: 'client' });
  const coordinatorRegistrationError = await new Promise((resolve) => {
    controller.registerStep1(
      {
        body: {
          mobile: '9876543210',
          emergencyContactNumber: '9876543211',
          email: 'owner@example.com',
          operatingStates: ['Delhi']
        }
      },
      {},
      resolve
    );
  });

  assert.equal(coordinatorRegistrationError.code, 'ROLE_ALREADY_REGISTERED');
  assert.equal(
    coordinatorRegistrationError.message,
    'You are already registered for the client role.'
  );
});

test('client media registration token requires a client with recorded consent', async (t) => {
  const originalFindById = Client.findById;
  t.after(() => {
    Client.findById = originalFindById;
  });
  Client.findById = async () => ({
    _id: 'client-profile-id',
    deviceDataConsentAt: new Date()
  });

  const token = jwt.sign(
    {
      sub: 'client-profile-id',
      purpose: 'client-register-media'
    },
    process.env.JWT_ACCESS_SECRET,
    { expiresIn: '1m' }
  );
  const req = {
    body: {},
    query: {},
    get: () => token
  };
  await new Promise((resolve, reject) => {
    controller.requireRegistrationMediaToken(req, {}, (error) => {
      if (error) {
        reject(error);
      } else {
        resolve();
      }
    });
  });

  assert.deepEqual(req.registrationMediaOwner, {
    type: 'client',
    id: 'client-profile-id'
  });
});
