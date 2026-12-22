const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  code: { type: String, unique: true, required: true },
  applicant: { type: mongoose.Schema.Types.ObjectId, ref: 'Coordinator' },
  applicantClient: { type: mongoose.Schema.Types.ObjectId, ref: 'Client' },
  forMobile: String,
  forEmail: String,
  targetRole: { type: String, enum: ['coordinator', 'client'], default: 'coordinator' },
  status: { type: String, enum: ['unused', 'used', 'expired', 'revoked'], default: 'unused' },
  issuedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
  expiresAt: { type: Date, required: true },
  usedAt: Date
}, { timestamps: true });

schema.index({ status: 1, expiresAt: 1 });
schema.index({ status: 1, createdAt: -1 });
module.exports = mongoose.models.ReferralCode || mongoose.model('ReferralCode', schema);
