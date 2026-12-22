const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  purpose: { type: String, enum: ['admin_login', 'password_reset'], required: true },
  subjectUser: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
  codeHash: { type: String, required: true },
  expiresAt: { type: Date, required: true, expires: 0 },
  attempts: { type: Number, default: 0 },
  consumedAt: Date,
  resendAfter: Date
}, { timestamps: true });

schema.index({ purpose: 1, subjectUser: 1, consumedAt: 1, expiresAt: 1 });

module.exports = mongoose.models.OtpToken || mongoose.model('OtpToken', schema);
