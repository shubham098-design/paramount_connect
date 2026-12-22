process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/auth-password-reset-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const User = require('../Models/user.model');
const OtpToken = require('../Models/otp-token.model');
const AuditLog = require('../Models/audit.model');
const authSchemas = require('../Validations/auth.validation');
const emailService = require('../Services/email.service');
const tokens = require('../Services/tokens.service');
const { hashToken } = require('../Services/crypto.service');

let revokedUserId;
tokens.passwordHash = async (value) => `hashed:${value}`;
tokens.revokeAllRefreshTokens = async (userId) => {
  revokedUserId = userId;
};
const controller = require('../Controllers/auth.controller');

function invoke(handler, request) {
  return new Promise((resolve, reject) => {
    handler(request, {
      status(code) {
        this.statusCode = code;
        return this;
      },
      json(body) {
        resolve({ statusCode: this.statusCode, body });
      }
    }, reject);
  });
}

test('validates password reset requests for coordinator and client email OTPs', () => {
  assert.ok(OtpToken.schema.path('purpose').enumValues.includes('password_reset'));
  assert.equal(authSchemas.passwordResetRequest.safeParse({
    email: 'person@example.com',
    role: 'coordinator'
  }).success, true);
  assert.equal(authSchemas.passwordResetRequest.safeParse({
    email: 'person@example.com',
    role: 'client'
  }).success, true);
  assert.equal(authSchemas.passwordResetRequest.safeParse({
    email: 'person@example.com',
    role: 'admin'
  }).success, false);
  assert.equal(authSchemas.passwordResetComplete.safeParse({
    email: 'person@example.com',
    role: 'client',
    otp: '123456',
    newPassword: 'new-password'
  }).success, true);
  assert.equal(authSchemas.passwordResetComplete.safeParse({
    email: 'person@example.com',
    role: 'client',
    otp: '12345',
    newPassword: 'short'
  }).success, false);
});

test('password reset request uses a generic response and emails only active accounts', async (t) => {
  const originals = {
    userFindOne: User.findOne,
    otpFindOne: OtpToken.findOne,
    otpUpdateMany: OtpToken.updateMany,
    otpCreate: OtpToken.create,
    sendPasswordResetOtp: emailService.sendPasswordResetOtp
  };
  t.after(() => {
    User.findOne = originals.userFindOne;
    OtpToken.findOne = originals.otpFindOne;
    OtpToken.updateMany = originals.otpUpdateMany;
    OtpToken.create = originals.otpCreate;
    emailService.sendPasswordResetOtp = originals.sendPasswordResetOtp;
  });

  const user = {
    _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    email: 'person@example.com',
    userId: 'coordinator-1234',
    role: 'coordinator'
  };
  let foundUser;
  let sentMessage;
  let createdOtp;
  User.findOne = async (query) => {
    assert.deepEqual(query, {
      email: 'person@example.com',
      role: 'coordinator',
      status: 'active'
    });
    return foundUser;
  };
  OtpToken.findOne = async () => null;
  OtpToken.updateMany = async () => {};
  OtpToken.create = async (record) => {
    createdOtp = record;
    return { _id: 'otp-record-id' };
  };
  emailService.sendPasswordResetOtp = async (to, code, options) => {
    sentMessage = { to, code, options };
  };
  const request = {
    body: { email: ' Person@Example.com ', role: 'coordinator' },
    ip: '127.0.0.1'
  };

  const missingAccount = await invoke(controller.requestPasswordReset, request);
  foundUser = user;
  const existingAccount = await invoke(controller.requestPasswordReset, request);

  assert.equal(missingAccount.body.message, existingAccount.body.message);
  assert.equal(createdOtp.purpose, 'password_reset');
  assert.equal(createdOtp.subjectUser, user._id);
  assert.equal(sentMessage.to, user.email);
  assert.match(sentMessage.code, /^\d{6}$/);
  assert.equal(sentMessage.options.recipientType, 'coordinator');
  assert.equal('otp' in existingAccount.body.data, false);
});

test('password reset consumes its OTP, updates the password and revokes sessions', async (t) => {
  const originals = {
    userFindOne: User.findOne,
    otpFindOne: OtpToken.findOne,
    auditCreate: AuditLog.create,
    passwordHash: tokens.passwordHash,
    revokeAllRefreshTokens: tokens.revokeAllRefreshTokens
  };
  const user = {
    _id: 'bbbbbbbbbbbbbbbbbbbbbbbb',
    email: 'client@example.com',
    role: 'client',
    passwordHash: 'old-hash',
    mustChangePassword: true,
    failedLoginCount: 4,
    lockUntil: new Date(),
    save: async () => {}
  };
  const code = '654321';
  const record = {
    subjectUser: user._id,
    codeHash: hashToken(`${user._id}:${code}`),
    attempts: 0,
    save: async () => {}
  };
  t.after(() => {
    User.findOne = originals.userFindOne;
    OtpToken.findOne = originals.otpFindOne;
    AuditLog.create = originals.auditCreate;
    tokens.passwordHash = originals.passwordHash;
    tokens.revokeAllRefreshTokens = originals.revokeAllRefreshTokens;
  });

  User.findOne = () => ({
    select: async (projection) => {
      assert.equal(projection, '+passwordHash');
      return user;
    }
  });
  OtpToken.findOne = () => ({
    sort: async () => record
  });
  AuditLog.create = async () => {};
  tokens.passwordHash = async (value) => `hashed:${value}`;
  tokens.revokeAllRefreshTokens = async (userId) => {
    revokedUserId = userId;
  };

  const result = await invoke(controller.completePasswordReset, {
    body: {
      email: user.email,
      role: user.role,
      otp: code,
      newPassword: 'new-client-password'
    },
    ip: '127.0.0.1'
  });

  assert.equal(result.body.success, true);
  assert.equal(user.passwordHash, 'hashed:new-client-password');
  assert.equal(user.mustChangePassword, false);
  assert.equal(user.failedLoginCount, 0);
  assert.equal(user.lockUntil, undefined);
  assert.ok(record.consumedAt instanceof Date);
  assert.equal(revokedUserId, user._id);
});
