const mongoose = require('mongoose');
const { STATES, REQUIRED_DOCUMENTS } = require('../Config/constants');

const schema = new mongoose.Schema({
  key: { type: String, unique: true, default: 'main' },
  allowedStates: { type: [String], default: STATES },
  maxOperatingStates: { type: Number, default: 4 },
  conferenceCallDays: { type: Number, default: 15 },
  requiredDocuments: { type: [String], default: REQUIRED_DOCUMENTS },
  scopeOfWorkText: { type: String, default: 'Source and register clients in your approved states. Hold the 15-day conference call with Head Office after each client registration.' },
  adminOtpRequired: { type: Boolean, default: false }
}, { timestamps: true });

module.exports = mongoose.models.Settings || mongoose.model('Settings', schema);
