process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-email-test';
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

test('sends coordinator reminders through configured SMTP and escapes HTML names', async (t) => {
  const originalCreateTransport = nodemailer.createTransport;
  const originalEmailLogCreate = EmailLog.create;
  let transportOptions;
  let sentMessage;
  t.after(() => {
    nodemailer.createTransport = originalCreateTransport;
    EmailLog.create = originalEmailLogCreate;
  });

  EmailLog.create = async (details) => ({ ...details, save: async () => {} });
  nodemailer.createTransport = (options) => {
    transportOptions = options;
    return {
      sendMail: async (message) => {
        sentMessage = message;
        return { messageId: 'test-message-id' };
      }
    };
  };

  await emailService.sendCoordinatorReminder('coordinator@example.com', '<Coordinator>');

  assert.equal(transportOptions.host, 'smtp.gmail.com');
  assert.equal(transportOptions.port, 587);
  assert.equal(sentMessage.to, 'coordinator@example.com');
  assert.equal(sentMessage.subject, 'PESI coordinator profile reminder');
  assert.match(sentMessage.text, /<Coordinator>/);
  assert.match(sentMessage.html, /&lt;Coordinator&gt;/);
});

