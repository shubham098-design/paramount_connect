const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true },
  coordinatorCode: { type: String, unique: true, sparse: true },
  fullName: { type: String, required: true, trim: true },
  fatherName: { type: String, required: true, trim: true },
  dateOfBirth: { type: Date, required: true },
  gender: { type: String, enum: ['Male', 'Female', 'Transgender'], required: true },
  maritalStatus: { type: String, trim: true },
  email: { type: String, required: true, lowercase: true },
  mobile: { type: String, required: true },
  emergencyContactNumber: { type: String, required: true },
  permanentAddress: { type: String, required: true, trim: true },
  communicationAddress: { type: String, required: true, trim: true },
  city: { type: String, required: true },
  homeBase: String,
  bloodGroup: { type: String, trim: true },
  profilePhoto: {
    storageKey: String,
    url: String,
    originalName: String,
    mime: String,
    size: Number
  },
  operatingStates: { type: [String], default: [] },
  status: { type: String, enum: ['pending_referral', 'referral_sent', 'active', 'suspended'], default: 'pending_referral' },
  referralCode: { type: mongoose.Schema.Types.ObjectId, ref: 'ReferralCode' },
  deviceDataConsentAt: Date,
  liveLocationSharingEnabled: { type: Boolean, default: false },
  lastLocation: {
    type: new mongoose.Schema({
      latitude: { type: Number, min: -90, max: 90, required: true },
      longitude: { type: Number, min: -180, max: 180, required: true },
      capturedAt: { type: Date, required: true }
    }, { _id: false }),
    default: undefined
  },
  activatedAt: Date
}, { timestamps: true });

schema.index({ status: 1, createdAt: -1 });
module.exports = mongoose.models.Coordinator || mongoose.model('Coordinator', schema);
