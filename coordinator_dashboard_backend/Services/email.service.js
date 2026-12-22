const nodemailer = require('nodemailer');
const env = require('../Config/env');
const EmailLog = require('../Models/email-log.model');
const AppError = require('../Utils/AppError');

let transporter;

function isConfigured() {
  return Boolean(env.SMTP_HOST.trim() && env.SMTP_USER.trim() && env.SMTP_PASS);
}

function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, (character) => ({
    '&': '&amp;',
    '<': '&lt;',
    '>': '&gt;',
    '"': '&quot;',
    "'": '&#39;'
  })[character]);
}

async function sendEmail({
  to,
  recipientName,
  recipientType,
  template,
  subject,
  text,
  html,
  triggeredBy,
  failureMessage
}) {
  let log;
  try {
    log = await EmailLog.create({
      recipientEmail: to,
      recipientName,
      recipientType,
      template,
      subject,
      status: 'queued',
      triggeredBy
    });
  } catch (error) {
    console.error('Email delivery log could not be created', error.code || error.name);
    throw new AppError('Email could not be sent because its delivery log could not be created', 503, 'EMAIL_LOG_WRITE_FAILED');
  }

  if (!isConfigured()) {
    log.status = 'failed';
    log.errorCode = 'EMAIL_NOT_CONFIGURED';
    try {
      await log.save();
    } catch (error) {
      console.error('Email delivery failure could not be recorded', error.code || error.name);
    }
    throw new AppError('Email delivery is not configured on the server', 503, 'EMAIL_NOT_CONFIGURED');
  }

  let result;
  try {
    if (!transporter) {
      transporter = nodemailer.createTransport({
        host: env.SMTP_HOST,
        port: env.SMTP_PORT,
        secure: env.SMTP_SECURE === 'true',
        auth: {
          user: env.SMTP_USER,
          pass: env.SMTP_PASS
        }
      });
    }
    result = await transporter.sendMail({
      from: env.SMTP_FROM || env.SMTP_USER,
      to,
      subject,
      text,
      html
    });
  } catch (error) {
    log.status = 'failed';
    log.errorCode = error.code || error.name || 'EMAIL_DELIVERY_FAILED';
    try {
      await log.save();
    } catch (logError) {
      console.error('Email delivery failure could not be recorded', logError.code || logError.name);
    }
    console.error('Email delivery failed', error.code || error.name);
    throw new AppError(failureMessage, 502, 'EMAIL_DELIVERY_FAILED');
  }

  log.status = 'sent';
  log.providerMessageId = result.messageId;
  try {
    await log.save();
  } catch (error) {
    console.error('Email was delivered but its status could not be recorded', error.code || error.name);
  }
  return result;
}

async function sendReferralCode(to, name, code, options = {}) {
  const safeName = String(name || 'Coordinator');
  const message = `Hello ${safeName},\n\nYour PESI referral code is ${code}.\nIt expires in 7 days.\n\nPESI Admin`;

  return sendEmail({
    to,
    recipientName: safeName,
    recipientType: options.recipientType || 'coordinator',
    template: 'referral_code',
    subject: 'Your PESI referral code',
    text: message,
    html: `<p>Hello ${escapeHtml(safeName)},</p><p>Your PESI referral code is <strong>${escapeHtml(code)}</strong>.</p><p>It expires in 7 days.</p><p>PESI Admin</p>`,
    triggeredBy: options.triggeredBy,
    failureMessage: 'Referral code email could not be sent. Check the email provider settings and try again.'
  });
}

async function sendCoordinatorReminder(to, name, options = {}) {
  const safeName = String(name || 'Coordinator');
  const missingDocuments = Array.isArray(options.missingDocuments)
    ? options.missingDocuments.filter((item) => typeof item === 'string' && item.trim())
    : [];
  const documentList = missingDocuments.length
    ? `\n\nPending documents:\n${missingDocuments.map((item) => `- ${item}`).join('\n')}`
    : '';
  const text = `Hello ${safeName},\n\nThis is a reminder to review and complete any pending PESI coordinator profile or document requirements.${documentList}\n\nIf you have already completed them, please disregard this message.\n\nPESI Admin`;
  const htmlList = missingDocuments.length
    ? `<p>Pending documents:</p><ul>${missingDocuments.map((item) => `<li>${escapeHtml(item)}</li>`).join('')}</ul>`
    : '';
  return sendEmail({
    to,
    recipientName: safeName,
    recipientType: 'coordinator',
    template: missingDocuments.length ? 'missing_certificate' : 'coordinator_reminder',
    subject: missingDocuments.length ? 'PESI coordinator documents need attention' : 'PESI coordinator profile reminder',
    text,
    html: `<p>Hello ${escapeHtml(safeName)},</p><p>This is a reminder to review and complete any pending PESI coordinator profile or document requirements.</p>${htmlList}<p>If you have already completed them, please disregard this message.</p><p>PESI Admin</p>`,
    triggeredBy: options.triggeredBy,
    failureMessage: 'Coordinator reminder email could not be sent. Check the email provider settings and try again.'
  });
}

async function sendAdminOtp(to, code, options = {}) {
  const safeCode = escapeHtml(code);
  return sendEmail({
    to,
    recipientName: options.recipientName || 'Admin',
    recipientType: 'admin',
    template: 'admin_login_otp',
    subject: 'Your PESI admin sign-in code',
    text: `Your PESI admin sign-in code is ${code}. It expires in 5 minutes. Do not share this code with anyone.`,
    html: `<p>Your PESI admin sign-in code is <strong>${safeCode}</strong>.</p><p>It expires in 5 minutes. Do not share this code with anyone.</p>`,
    triggeredBy: options.triggeredBy,
    failureMessage: 'Admin sign-in code email could not be sent. Check the email provider settings and try again.'
  });
}

async function sendPasswordResetOtp(to, code, options = {}) {
  const safeName = String(options.recipientName || 'there');
  const safeCode = escapeHtml(code);
  return sendEmail({
    to,
    recipientName: safeName,
    recipientType: options.recipientType,
    template: 'password_reset_otp',
    subject: 'Your PESI password reset code',
    text: `Hello ${safeName},\n\nYour PESI password reset code is ${code}. It expires in 5 minutes. If you did not request this, you can ignore this email.\n\nDo not share this code with anyone.`,
    html: `<p>Hello ${escapeHtml(safeName)},</p><p>Your PESI password reset code is <strong>${safeCode}</strong>.</p><p>It expires in 5 minutes. If you did not request this, you can ignore this email.</p><p>Do not share this code with anyone.</p>`,
    failureMessage: 'Password reset email could not be sent. Please try again later.'
  });
}

async function sendClientCallReminder(to, name, coordinatorName, dueAt, options = {}) {
  const safeName = String(name || 'Client');
  const safeCoordinator = String(coordinatorName || 'PESI team');
  const dueDate = dueAt ? new Date(dueAt).toLocaleDateString('en-IN') : 'as soon as possible';
  return sendEmail({
    to,
    recipientName: safeName,
    recipientType: 'client',
    template: 'call_due',
    subject: 'PESI follow-up call reminder',
    text: `Hello ${safeName},\n\nYour 15-day follow-up call with ${safeCoordinator} is due ${dueDate}. Please contact your coordinator to confirm a suitable time.\n\nPESI Admin`,
    html: `<p>Hello ${escapeHtml(safeName)},</p><p>Your 15-day follow-up call with ${escapeHtml(safeCoordinator)} is due ${escapeHtml(dueDate)}. Please contact your coordinator to confirm a suitable time.</p><p>PESI Admin</p>`,
    triggeredBy: options.triggeredBy,
    failureMessage: 'Client call reminder email could not be sent. Check the email provider settings and try again.'
  });
}

module.exports = {
  isConfigured,
  sendReferralCode,
  sendCoordinatorReminder,
  sendAdminOtp,
  sendPasswordResetOtp,
  sendClientCallReminder
};
