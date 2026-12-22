process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-admin-coordinator-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Coordinator = require('../Models/coordinator.model');
const Contact = require('../Models/contact.model');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const Document = require('../Models/document.model');
const ShareRequest = require('../Models/share-request.model');
const Client = require('../Models/client.model');
const AuditLog = require('../Models/audit.model');
const emailService = require('../Services/email.service');
const controller = require('../Controllers/admin.controller');

function queryResult(items) {
  return {
    populate() { return this; },
    sort() { return this; },
    skip() { return this; },
    limit() { return this; },
    select() { return Promise.resolve(items); },
    then(resolve, reject) { return Promise.resolve(items).then(resolve, reject); }
  };
}

test('admin coordinator detail returns saved contacts, location and media URLs', async (t) => {
  const originals = {
    coordinatorFindById: Coordinator.findById,
    contactFind: Contact.find,
    contactCountDocuments: Contact.countDocuments,
    mediaFind: CoordinatorMedia.find,
    documentFind: Document.find,
    shareFind: ShareRequest.find,
    clientFind: Client.find,
    clientCountDocuments: Client.countDocuments
  };
  t.after(() => {
    Coordinator.findById = originals.coordinatorFindById;
    Contact.find = originals.contactFind;
    Contact.countDocuments = originals.contactCountDocuments;
    CoordinatorMedia.find = originals.mediaFind;
    Document.find = originals.documentFind;
    ShareRequest.find = originals.shareFind;
    Client.find = originals.clientFind;
    Client.countDocuments = originals.clientCountDocuments;
  });

  const coordinator = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    fullName: 'Test Coordinator',
    coordinatorCode: 'CRD-1001',
    mobile: '9876543210',
    email: 'coordinator@example.com',
    city: 'Delhi',
    homeBase: 'Delhi',
    permanentAddress: 'Permanent address',
    communicationAddress: 'Communication address',
    operatingStates: ['Delhi'],
    lastLocation: { latitude: 28.6, longitude: 77.2, capturedAt: new Date() },
    liveLocationSharingEnabled: false,
    status: 'active',
    user: { status: 'active' }
  };
  Coordinator.findById = () => ({
    populate() { return this; },
    then(resolve, reject) {
      return Promise.resolve(coordinator).then(resolve, reject);
    }
  });
  Contact.find = () => queryResult([{ _id: 'contact-id', name: 'Saved contact', phone: '9876500000' }]);
  Contact.countDocuments = async () => 1;
  CoordinatorMedia.find = () => queryResult([{
    _id: 'media-id',
    kind: 'image',
    file: { url: 'https://images.example.test/photo.jpg', originalName: 'photo.jpg', mime: 'image/jpeg' }
  }]);
  Document.find = async () => [];
  ShareRequest.find = () => ({ populate: async () => [] });
  Client.find = () => queryResult([]);
  Client.countDocuments = async () => 0;

  const response = await new Promise((resolve, reject) => {
    controller.coordinatorDetail(
      { params: { id: coordinator._id } },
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

  assert.equal(response.statusCode, 200);
  assert.equal(response.body.data.location.lastLocation.latitude, 28.6);
  assert.equal(response.body.data.contacts.total, 1);
  assert.equal(response.body.data.contacts.items[0].phone, '9876500000');
  assert.equal(response.body.data.media[0].url, 'https://images.example.test/photo.jpg');
  assert.equal(response.body.data.accountStatus, 'active');
  assert.equal('aadhaar' in response.body.data.idCard, false);
});

test('coordinator reminder endpoint sends an email and returns its recipient', async (t) => {
  const originals = {
    coordinatorFindById: Coordinator.findById,
    sendCoordinatorReminder: emailService.sendCoordinatorReminder,
    auditCreate: AuditLog.create
  };
  t.after(() => {
    Coordinator.findById = originals.coordinatorFindById;
    emailService.sendCoordinatorReminder = originals.sendCoordinatorReminder;
    AuditLog.create = originals.auditCreate;
  });

  const coordinator = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    fullName: 'Test Coordinator',
    email: 'coordinator@example.com'
  };
  let sentTo;
  Coordinator.findById = async () => coordinator;
  emailService.sendCoordinatorReminder = async (email, name) => {
    sentTo = { email, name };
  };
  AuditLog.create = async () => {};

  const response = await new Promise((resolve, reject) => {
    controller.remindCoordinator(
      { params: { id: coordinator._id }, user: { _id: 'admin-id', role: 'admin' } },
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

  assert.deepEqual(sentTo, { email: coordinator.email, name: coordinator.fullName });
  assert.equal(response.body.data.recipientEmail, coordinator.email);
});

test('client search includes proposal location and matching coordinator', async (t) => {
  const originals = {
    coordinatorFind: Coordinator.find,
    clientFind: Client.find,
    clientCountDocuments: Client.countDocuments
  };
  t.after(() => {
    Coordinator.find = originals.coordinatorFind;
    Client.find = originals.clientFind;
    Client.countDocuments = originals.clientCountDocuments;
  });

  const coordinatorId = 'bbbbbbbbbbbbbbbbbbbbbbbb';
  let clientFilter;
  Coordinator.find = () => queryResult([{ _id: coordinatorId }]);
  Client.find = (filter) => {
    clientFilter = filter;
    return queryResult([]);
  };
  Client.countDocuments = async () => 0;

  await new Promise((resolve, reject) => {
    controller.clients(
      { query: { search: 'Northwind', page: '1', limit: '100' } },
      {
        status() { return this; },
        json(body) { resolve(body); }
      },
      reject
    );
  });

  assert.equal(clientFilter.$or[0].name.source, 'Northwind');
  assert.deepEqual(clientFilter.$or[3].coordinator.$in, [coordinatorId]);
});
