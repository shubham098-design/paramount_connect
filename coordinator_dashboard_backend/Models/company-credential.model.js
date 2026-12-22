const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  key: { type: String, enum: ['gst', 'pan', 'bank', 'profile', 'agreement'], unique: true, required: true },
  label: { type: String, required: true },
  valueEncrypted: String,
  valueMasked: String,
  file: {
    storageKey: String,
    url: { type: String, trim: true },
    originalName: String,
    mime: String,
    size: Number
  },
  coordinatorCanRequest: { type: Boolean, default: true },
  updatedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }
}, { timestamps: true });

module.exports = mongoose.models.CompanyCredential || mongoose.model('CompanyCredential', schema);
