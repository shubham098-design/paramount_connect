const AuditLog = require('../Models/audit.model');

async function audit(req, action, entityType, entityId, meta = {}) {
  await AuditLog.create({
    actor: req.user?._id,
    actorRole: req.user?.role || 'system',
    action,
    entityType,
    entityId,
    meta,
    ip: req.ip
  });
}

module.exports = audit;
