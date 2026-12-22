function normalizePhone(value) {
  const digits = String(value || '').replace(/\D/g, '');
  const national = digits.startsWith('91') && digits.length === 12 ? digits.slice(2) : digits;
  const normalized = national.startsWith('0') && national.length === 11 ? national.slice(1) : national;
  return /^\d{10}$/.test(normalized) ? normalized : null;
}

module.exports = { normalizePhone };
