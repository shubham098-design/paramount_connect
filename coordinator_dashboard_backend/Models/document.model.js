const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  coordinator: { type: mongoose.Schema.Types.ObjectId, ref: 'Coordinator', required: true, index: true },
  type: { type: String, enum: ['signed_agreement', 'educational_certificate', 'gst_professional_certificate'], required: true },
  file: {
    storageKey: String,
    url: String,
    originalName: String,
    mime: String,
    size: Number
  },
  status: { type: String, enum: ['uploaded', 'verified', 'rejected'], default: 'uploaded' },
  reviewedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
  reviewNote: String
}, { timestamps: true });

schema.index({ coordinator: 1, type: 1 }, { unique: true });
module.exports = mongoose.models.Document || mongoose.model('Document', schema);
