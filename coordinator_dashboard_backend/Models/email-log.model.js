const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  recipientEmail: { type: String, required: true, trim: true, lowercase: true },
  recipientName: { type: String, trim: true, default: '' },
  recipientType: {
    type: String,
    enum: ['admin', 'applicant', 'client', 'coordinator'],
    required: true
  },
  template: { type: String, required: true, trim: true },
  subject: { type: String, required: true, trim: true },
  status: { type: String, enum: ['queued', 'sent', 'failed'], required: true },
  providerMessageId: String,
  errorCode: String,
  triggeredBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }
}, { timestamps: true });

schema.index({ createdAt: -1 });
schema.index({ status: 1, createdAt: -1 });

module.exports = mongoose.models.EmailLog || mongoose.model('EmailLog', schema);
