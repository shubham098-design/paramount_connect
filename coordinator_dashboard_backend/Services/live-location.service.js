const STALE_AFTER_MS = 2 * 60 * 1000;

function publicLocation(coordinator, now = Date.now()) {
  const location = coordinator.lastLocation;
  if (!location) return null;

  const capturedAt = new Date(location.capturedAt);
  return {
    coordinatorId: coordinator._id.toString(),
    coordinatorCode: coordinator.coordinatorCode,
    name: coordinator.fullName,
    latitude: location.latitude,
    longitude: location.longitude,
    capturedAt: capturedAt.toISOString(),
    isStale: now - capturedAt.getTime() >= STALE_AFTER_MS
  };
}

function publicClientLocation(client, now = Date.now()) {
  const location = client.lastLocation;
  if (!location) return null;
  const capturedAt = new Date(location.capturedAt);
  return {
    clientId: client._id.toString(),
    name: client.name,
    latitude: location.latitude,
    longitude: location.longitude,
    capturedAt: capturedAt.toISOString(),
    isStale: now - capturedAt.getTime() >= STALE_AFTER_MS,
    role: 'client'
  };
}

module.exports = {
  STALE_AFTER_MS,
  publicLocation,
  publicClientLocation
};
