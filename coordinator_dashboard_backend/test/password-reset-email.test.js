process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/password-reset-email-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';
process.env.SMTP_HOST = 'smtp.gmail.com';
process.env.SMTP_PORT = '587';
process.env.SMTP_SECURE = 'false';
process.env.SMTP_USER = 'admin@example.com';
process.env.SMTP_PASS = 'test-app-password';

const test = require('node:test');
const assert = require('node:assert/strict');
const nodemailer = require('nodemailer');
const EmailLog = require('../Models/email-log.model');
const emailService = require('../Services/email.service');

test('sends password reset OTPs with escaped email content', async (t) => {
  const originalCreateTransport = nodemailer.createTransport;
  const originalEmailLogCreate = EmailLog.create;
  let emailLog;
  let sentMessage;
  t.after(() => {
    nodemailer.createTransport = originalCreateTransport;
    EmailLog.create = originalEmailLogCreate;
  });

  EmailLog.create = async (details) => {
    emailLog = details;
    return { ...details, save: async () => {} };
  };
  nodemailer.createTransport = () => ({
    sendMail: async (message) => {
      sentMessage = message;
      return { messageId: 'password-reset-message-id' };
    }
  });

  await emailService.sendPasswordResetOtp(
    'client@example.com',
    '123456',
    { recipientName: '<Client>', recipientType: 'client' }
  );

  assert.equal(emailLog.recipientType, 'client');
  assert.equal(emailLog.template, 'password_reset_otp');
  assert.equal(sentMessage.to, 'client@example.com');
  assert.match(sentMessage.text, /123456/);
  assert.match(sentMessage.html, /&lt;Client&gt;/);
  assert.match(sentMessage.html, /<strong>123456<\/strong>/);
});
