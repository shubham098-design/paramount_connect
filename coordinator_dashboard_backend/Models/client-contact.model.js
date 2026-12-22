const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  client: { type: mongoose.Schema.Types.ObjectId, ref: 'Client', required: true },
  name: { type: String, trim: true, maxlength: 120, default: '' },
  phone: { type: String, required: true, trim: true, maxlength: 24 }
}, { timestamps: true });

schema.index({ client: 1, phone: 1 }, { unique: true });

module.exports = mongoose.models.ClientContact
  || mongoose.model('ClientContact', schema);
