process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-admin-dashboard-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const ShareRequest = require('../Models/share-request.model');
const controller = require('../Controllers/admin.controller');

function queryResult(items) {
  return {
    populate() { return this; },
    sort() { return this; },
    limit() { return this; },
    then(resolve, reject) { return Promise.resolve(items).then(resolve, reject); }
  };
}

function callController(handler, req = {}) {
  return new Promise((resolve, reject) => {
    handler(req, {
      status(statusCode) {
        this.statusCode = statusCode;
        return this;
      },
      json(body) {
        resolve(body);
      }
    }, reject);
  });
}

test('dashboard referral alerts only include applicants still waiting for a code', async (t) => {
  const originals = {
    coordinatorCountDocuments: Coordinator.countDocuments,
    coordinatorFind: Coordinator.find,
    clientCountDocuments: Client.countDocuments,
    clientFind: Client.find,
    shareFind: ShareRequest.find
  };
  t.after(() => {
    Coordinator.countDocuments = originals.coordinatorCountDocuments;
    Coordinator.find = originals.coordinatorFind;
    Client.countDocuments = originals.clientCountDocuments;
    Client.find = originals.clientFind;
    ShareRequest.find = originals.shareFind;
  });

  const coordinatorCountFilters = [];
  let actionQueueReferralFilter;
  Coordinator.countDocuments = async (filter) => {
    coordinatorCountFilters.push(filter);
    return 0;
  };
  Coordinator.find = (filter) => {
    actionQueueReferralFilter = filter;
    return queryResult([]);
  };
  Client.countDocuments = async () => 0;
  Client.find = () => queryResult([]);
  ShareRequest.find = () => queryResult([]);

  const summary = await callController(controller.dashboardSummary);
  await callController(controller.actionQueue);

  assert.ok(coordinatorCountFilters.some(
    (filter) => filter?.status === 'pending_referral',
  ));
  assert.deepEqual(actionQueueReferralFilter, { status: 'pending_referral' });
  assert.equal(summary.data.awaitingReferral, 0);
});
