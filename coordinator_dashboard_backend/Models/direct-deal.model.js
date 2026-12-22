const mongoose = require('mongoose');

const schema = new mongoose.Schema({
  companyName: { type: String, required: true, trim: true, index: true },
  mobile: { type: String, index: true },
  note: String,
  createdBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' }
}, { timestamps: true });

module.exports = mongoose.models.DirectDeal || mongoose.model('DirectDeal', schema);
