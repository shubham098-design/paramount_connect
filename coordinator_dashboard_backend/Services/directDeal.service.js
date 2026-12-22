const DirectDeal = require('../Models/direct-deal.model');
const { normalizePhone } = require('../Utils/phone');

async function check(client) {
  const phone = normalizePhone(client.mobile);
  const byPhone = phone
    ? await DirectDeal.exists({ mobile: phone })
    : null;
  const byName = await DirectDeal.exists({
    companyName: { $regex: `^${escapeRegex(client.name)}$`, $options: 'i' }
  });
  if (byPhone || byName) {
    return { status: 'overlap', reason: 'direct_deal_list', incentiveReduced: true };
  }
  return { status: 'clear', reason: null, incentiveReduced: false };
}

function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

module.exports = { check };
