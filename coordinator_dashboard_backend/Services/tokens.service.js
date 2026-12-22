const crypto = require('crypto');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const env = require('../Config/env');
const RefreshToken = require('../Models/refresh-token.model');
const User = require('../Models/user.model');
const { hashToken } = require('./crypto.service');

async function issueTokens(user, req) {
  const accessToken = jwt.sign(
    { sub: user._id.toString(), role: user.role },
    env.JWT_ACCESS_SECRET,
    { expiresIn: '15m' }
  );
  const refreshToken = crypto.randomBytes(48).toString('base64url');
  await RefreshToken.create({
    user: user._id,
    tokenHash: hashToken(refreshToken),
    expiresAt: new Date(Date.now() + 7 * 24 * 60 * 60 * 1000),
    userAgent: req.get('user-agent'),
    ip: req.ip
  });
  return { accessToken, refreshToken, tokenType: 'Bearer', expiresIn: 900 };
}

async function rotateRefreshToken(rawToken, req) {
  const record = await RefreshToken.findOneAndUpdate({
    tokenHash: hashToken(rawToken),
    revokedAt: { $exists: false },
    expiresAt: { $gt: new Date() }
  }, { $set: { revokedAt: new Date() } }, { new: false });
  if (!record) return null;
  const user = await User.findById(record.user);
  if (!user || user.status !== 'active') return null;
  const tokens = await issueTokens(user, req);
  return { user, tokens };
}

async function revokeRefreshToken(rawToken) {
  await RefreshToken.updateOne(
    { tokenHash: hashToken(rawToken), revokedAt: { $exists: false } },
    { $set: { revokedAt: new Date() } }
  );
}

async function revokeAllRefreshTokens(userId) {
  await RefreshToken.updateMany(
    { user: userId, revokedAt: { $exists: false } },
    { $set: { revokedAt: new Date() } }
  );
}

async function passwordHash(password) {
  return bcrypt.hash(password, 12);
}

module.exports = {
  issueTokens,
  rotateRefreshToken,
  revokeRefreshToken,
  revokeAllRefreshTokens,
  passwordHash
};
