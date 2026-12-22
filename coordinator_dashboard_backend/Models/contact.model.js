const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  coordinator: { type: mongoose.Schema.Types.ObjectId, ref: 'Coordinator', required: true },
  name: { type: String, trim: true, maxlength: 120, default: '' },
  phone: { type: String, required: true, trim: true, maxlength: 24 }
}, { timestamps: true });

schema.index({ coordinator: 1, phone: 1 }, { unique: true });

module.exports = mongoose.models.Contact || mongoose.model('Contact', schema);
