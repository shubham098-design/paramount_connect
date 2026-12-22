const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  actor: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
  actorRole: String,
  action: { type: String, required: true, index: true },
  entityType: String,
  entityId: mongoose.Schema.Types.Mixed,
  meta: mongoose.Schema.Types.Mixed,
  ip: String
}, { timestamps: true });

module.exports = mongoose.models.AuditLog || mongoose.model('AuditLog', schema);
