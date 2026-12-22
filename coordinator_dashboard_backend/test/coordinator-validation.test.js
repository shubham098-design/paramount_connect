const test = require('node:test');
const assert = require('node:assert/strict');
const schemas = require('../Validations/coordinator.validation');

test('location validation accepts valid coordinates only', () => {
  assert.equal(
    schemas.location.safeParse({ latitude: 28.6139, longitude: 77.209 }).success,
    true
  );
  assert.equal(
    schemas.location.safeParse({ latitude: 91, longitude: 77.209 }).success,
    false
  );
  assert.equal(
    schemas.location.safeParse({ latitude: 28.6139, longitude: 181 }).success,
    false
  );
  assert.equal(
    schemas.location.safeParse({
      latitude: 28.6139,
      longitude: 77.209,
      capturedAt: new Date()
    }).success,
    false
  );
});

test('live location starts only with consent and valid coordinates', () => {
  assert.equal(
    schemas.liveLocationStart.safeParse({
      consent: true,
      location: { latitude: 28.6139, longitude: 77.209 }
    }).success,
    true
  );
  assert.equal(
    schemas.liveLocationStart.safeParse({
      consent: false,
      location: { latitude: 28.6139, longitude: 77.209 }
    }).success,
    false
  );
  assert.equal(
    schemas.liveLocationStart.safeParse({
      consent: true,
      location: { latitude: 91, longitude: 77.209 }
    }).success,
    false
  );
});
