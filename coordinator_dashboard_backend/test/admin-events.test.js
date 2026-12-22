const test = require('node:test');
const assert = require('node:assert/strict');
const { classifyChange } = require('../Services/admin-events.service');

test('admin events classify referral-affecting coordinator changes only', () => {
  assert.equal(classifyChange('Coordinator', {
    operationType: 'insert',
    fullDocument: { status: 'pending_referral' }
  }), 'referrals');
  assert.equal(classifyChange('Coordinator', {
    operationType: 'update',
    fullDocument: { status: 'active' },
    updateDescription: { updatedFields: { lastLocation: { latitude: 28 } } }
  }), null);
  assert.equal(classifyChange('Coordinator', {
    operationType: 'update',
    fullDocument: { status: 'active' },
    updateDescription: { updatedFields: { status: 'referral_sent' } }
  }), 'referrals');
});

test('admin events watch independent client referral changes and share requests', () => {
  assert.equal(classifyChange('Client', {
    operationType: 'insert',
    fullDocument: { referralStatus: 'pending_referral' }
  }), 'referrals');
  assert.equal(classifyChange('Client', {
    operationType: 'insert',
    fullDocument: { coordinator: 'coordinator-id', referralStatus: 'pending_referral' }
  }), null);
  assert.equal(classifyChange('ShareRequest', {
    operationType: 'update'
  }), 'shares');
});

test('admin events classify account status and account deletion updates', () => {
  assert.equal(classifyChange('User', {
    operationType: 'update',
    fullDocument: { role: 'client', status: 'disabled' },
    updateDescription: { updatedFields: { status: 'disabled' } }
  }), 'clients');
  assert.deepEqual(classifyChange('Coordinator', {
    operationType: 'delete'
  }), ['referrals', 'coordinators']);
  assert.deepEqual(classifyChange('Client', {
    operationType: 'delete'
  }), ['referrals', 'clients']);
});
