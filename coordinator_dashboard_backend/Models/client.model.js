const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  coordinator: { type: mongoose.Schema.Types.ObjectId, ref: 'Coordinator', index: true },
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', unique: true, sparse: true },
  name: { type: String, required: true, trim: true },
  city: { type: String, required: true, trim: true },
  proposalCity: { type: String, trim: true, default: '' },
  proposalLocation: { type: String, required: true },
  proposalType: { type: String, trim: true, default: '' },
  gender: [{ type: String, enum: ['male', 'female'] }],
  mobile: String,
  email: String,
  contactPrivacy: { type: Boolean, default: true },
  profilePhoto: {
    storageKey: String,
    url: String,
    originalName: String,
    mime: String,
    size: Number
  },
  liveLocationSharingEnabled: { type: Boolean, default: false },
  lastLocation: {
    latitude: { type: Number, min: -90, max: 90 },
    longitude: { type: Number, min: -180, max: 180 },
    capturedAt: Date
  },
  deviceDataConsentAt: Date,
  proposalStatus: { type: String, enum: ['under_review', 'approved', 'active', 'rejected'], default: 'under_review' },
  referralStatus: { type: String, enum: ['pending_referral', 'referral_sent', 'active'], default: 'pending_referral' },
  referralCode: { type: mongoose.Schema.Types.ObjectId, ref: 'ReferralCode' },
  agreementStatus: { type: String, enum: ['pending', 'signed'], default: 'pending' },
  callStatus: { type: String, enum: ['pending', 'scheduled', 'due', 'done'], default: 'pending' },
  callDueAt: Date,
  callScheduledAt: Date,
  callDoneAt: Date,
  callSlotRequestedAt: Date,
  directDeal: {
    status: { type: String, enum: ['clear', 'overlap', 'under_review'], default: 'clear' },
    reason: { type: String, enum: ['direct_deal_list', 'contact_match', 'manual', null], default: null },
    incentiveReduced: { type: Boolean, default: false },
    note: String
  }
}, { timestamps: true });

schema.index({ coordinator: 1, createdAt: -1 });
schema.index({ proposalStatus: 1 });
schema.index({ 'directDeal.status': 1, createdAt: -1 });
schema.index({ callSlotRequestedAt: -1 });
schema.index({ callStatus: 1, createdAt: -1 });
schema.index({ callStatus: 1, callDueAt: 1 });
module.exports = mongoose.models.Client || mongoose.model('Client', schema);
