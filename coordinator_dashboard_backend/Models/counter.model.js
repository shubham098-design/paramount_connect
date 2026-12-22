const mongoose = require('mongoose');

const schema = new mongoose.Schema({ name: { type: String, unique: true }, seq: { type: Number, default: 1041 } }, { timestamps: true });
module.exports = mongoose.models.Counter || mongoose.model('Counter', schema);
