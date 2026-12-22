const mongoose = require('mongoose');

const userSchema = new mongoose.Schema({
  role: { type: String, enum: ['admin', 'coordinator', 'client'], required: true },
  userId: { type: String, lowercase: true, trim: true, sparse: true, unique: true },
  email: { type: String, lowercase: true, trim: true },
  mobile: { type: String, trim: true },
  passwordHash: { type: String, required: true, select: false },
  status: { type: String, enum: ['active', 'disabled'], default: 'active' },
  mustChangePassword: { type: Boolean, default: false },
  failedLoginCount: { type: Number, default: 0 },
  lockUntil: Date,
  lastLoginAt: Date
}, { timestamps: true });

module.exports = mongoose.models.User || mongoose.model('User', userSchema);
