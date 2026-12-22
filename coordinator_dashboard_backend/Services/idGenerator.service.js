const crypto = require('crypto');
const Counter = require('../Models/counter.model');

async function nextCoordinatorCode() {
  const counter = await Counter.findOneAndUpdate(
    { name: 'coordinator' },
    { $inc: { seq: 1 } },
    { new: true, upsert: true, setDefaultsOnInsert: true }
  );
  return `CRD-${String(counter.seq).padStart(4, '0')}`;
}

function coordinatorUserIdBase(name, mobile) {
  const nameHint = String(name)
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/[^a-z\d]+/gi, '-')
    .replace(/^-|-$/g, '')
    .slice(0, 24)
    .replace(/-+$/g, '')
    .toLowerCase() || 'coordinator';
  const mobileSuffix = String(mobile).replace(/\D/g, '').slice(-4);
  return `${nameHint}-${mobileSuffix}`;
}

function referralCode(city) {
  const cityCode = String(city).replace(/[^a-z]/gi, '').slice(0, 3).toUpperCase().padEnd(3, 'X');
  return `PESI-${cityCode}-${crypto.randomInt(1000, 10000)}`;
}

module.exports = {
  nextCoordinatorCode,
  coordinatorUserIdBase,
  referralCode
};
