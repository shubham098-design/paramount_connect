function maskValue(key, value) {
  const text = String(value || '');
  if (key === 'bank') return `HDFC •••• ${text.slice(-4)}`;
  if (text.length <= 4) return 'X'.repeat(text.length);
  return `${text.slice(0, 2)}${'X'.repeat(Math.max(3, text.length - 6))}${text.slice(-4)}`;
}

module.exports = { maskValue };
