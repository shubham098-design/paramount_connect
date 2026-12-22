const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  coordinator: { type: mongoose.Schema.Types.ObjectId, ref: 'Coordinator' },
  client: { type: mongoose.Schema.Types.ObjectId, ref: 'Client' },
  items: [{ type: String, enum: ['gst', 'pan', 'bank', 'profile', 'agreement'] }],
  status: { type: String, enum: ['pending', 'approved', 'rejected'], default: 'pending' },
  decidedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
  decidedAt: Date,
  rejectReason: String
}, { timestamps: true });

schema.index({ coordinator: 1, createdAt: -1 });
schema.index({ status: 1, createdAt: -1 });
schema.index({ client: 1, status: 1, items: 1 });

module.exports = mongoose.models.ShareRequest || mongoose.model('ShareRequest', schema);
