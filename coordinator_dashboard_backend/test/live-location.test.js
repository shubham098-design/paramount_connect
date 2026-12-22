const test = require('node:test');
const assert = require('node:assert/strict');
const liveLocation = require('../Services/live-location.service');

test('live location response reflects the latest persisted coordinator location', () => {
  const coordinator = {
    _id: 'live-location-latest-test',
    coordinatorCode: 'CRD-1001',
    fullName: 'Test Coordinator',
    lastLocation: {
      latitude: 28.7,
      longitude: 77.3,
      capturedAt: new Date(31_000)
    }
  };

  assert.deepEqual(liveLocation.publicLocation(coordinator, 31_000), {
    coordinatorId: 'live-location-latest-test',
    coordinatorCode: 'CRD-1001',
    name: 'Test Coordinator',
    latitude: 28.7,
    longitude: 77.3,
    capturedAt: new Date(31_000).toISOString(),
    isStale: false
  });
});

test('live location is marked stale without deleting its persisted record', () => {
  const coordinator = {
    _id: 'live-location-stale-test',
    coordinatorCode: 'CRD-1002',
    fullName: 'Test Coordinator',
    lastLocation: {
      latitude: 28.6,
      longitude: 77.2,
      capturedAt: new Date(1_000)
    }
  };

  const location = liveLocation.publicLocation(
    coordinator,
    1_000 + liveLocation.STALE_AFTER_MS
  );

  assert.equal(location.isStale, true);
  assert.equal(location.latitude, 28.6);
});

test('coordinators without a saved location are omitted from admin results', () => {
  assert.equal(
    liveLocation.publicLocation({ _id: 'no-location', fullName: 'No Location' }),
    null
  );
});
