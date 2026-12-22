const OtpToken = require('../Models/otp-token.model');
const crypto = require('crypto');
const { hashToken } = require('./crypto.service');

async function createOtp({ purpose, subjectUser, code }) {
  const subject = subjectUser;
  const otpCode = code || String(crypto.randomInt(100000, 1000000));
  const active = await OtpToken.findOne({
    purpose,
    subjectUser,
    consumedAt: { $exists: false },
    expiresAt: { $gt: new Date() }
  });
  if (active?.resendAfter && active.resendAfter > new Date()) {
    return { cooldown: true, resendAfter: active.resendAfter };
  }
  await OtpToken.updateMany(
    {
      purpose,
      subjectUser,
      consumedAt: { $exists: false }
    },
    { $set: { consumedAt: new Date() } }
  );
  const record = await OtpToken.create({
    purpose,
    subjectUser,
    codeHash: hashToken(`${subject}:${otpCode}`),
    expiresAt: new Date(Date.now() + 5 * 60 * 1000),
    resendAfter: new Date(Date.now() + 30 * 1000)
  });
  return { id: record._id, resendAfter: record.resendAfter, code: otpCode, cooldown: false };
}

async function verifyOtp({ recordId, subjectUser, code, purpose }) {
  const subject = subjectUser;
  const record = await OtpToken.findOne({
    purpose,
    ...(recordId ? { _id: recordId } : {}),
    subjectUser,
    consumedAt: { $exists: false },
    expiresAt: { $gt: new Date() }
  }).sort({ createdAt: -1 });
  if (!record || record.attempts >= 3) return null;
  const tokenHash = hashToken(`${subject}:${code}`);
  const expectedHash = record.codeHash;
  if (!crypto.timingSafeEqual(Buffer.from(tokenHash), Buffer.from(expectedHash))) {
    record.attempts += 1;
    await record.save();
    return null;
  }
  record.consumedAt = new Date();
  await record.save();
  return record;
}

async function cancelOtp({ recordId, subjectUser }) {
  await OtpToken.updateOne(
    { _id: recordId, subjectUser, consumedAt: { $exists: false } },
    { $set: { consumedAt: new Date() } }
  );
}

module.exports = { createOtp, verifyOtp, cancelOtp };
