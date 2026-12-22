const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  coordinator: { type: mongoose.Schema.Types.ObjectId, ref: 'Coordinator', required: true },
  uploadId: { type: String, required: true, match: /^[a-f\d]{32}$/i },
  kind: { type: String, enum: ['image', 'document'], required: true },
  file: {
    storageKey: { type: String, required: true },
    url: { type: String, required: true, trim: true },
    originalName: { type: String, required: true, trim: true },
    mime: { type: String, required: true, trim: true },
    size: { type: Number, required: true, min: 0 }
  }
}, { timestamps: true });

schema.index({ coordinator: 1, uploadId: 1 }, { unique: true });
schema.index({ coordinator: 1, createdAt: -1 });

module.exports = mongoose.models.CoordinatorMedia
  || mongoose.model('CoordinatorMedia', schema);
