const Client = require('../Models/client.model');
const path = require('path');
const ShareRequest = require('../Models/share-request.model');
const CompanyCredential = require('../Models/company-credential.model');
const AppError = require('../Utils/AppError');
const asyncHandler = require('../Utils/asyncHandler');
const { success } = require('../Utils/response');
const storage = require('../Services/storage.service');
const audit = require('../Middleware/audit');

async function ownClient(userId) {
  const client = await Client.findOne({ user: userId }).populate('coordinator');
  if (!client) throw new AppError('Client profile not found', 404, 'NOT_FOUND');
  return client;
}

function callDueInDays(client) {
  if (!client.callDueAt) return null;
  return Math.max(0, Math.ceil((client.callDueAt.getTime() - Date.now()) / 86400000));
}

exports.home = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  const coordinator = client.coordinator;
  const dueInDays = callDueInDays(client);
  let callStatus = client.callStatus;
  if (callStatus !== 'done' && callStatus !== 'scheduled' && dueInDays !== null && dueInDays <= 3) {
    callStatus = 'due';
  }
  const timeline = [
    { key: 'registered', state: 'done' },
    {
      key: 'conference_call',
      state: callStatus === 'done' ? 'done' : callStatus === 'scheduled' ? 'current' : 'current',
      dueInDays
    },
    { key: 'agreement', state: client.agreementStatus === 'signed' ? 'done' : 'upcoming' }
  ];
  return success(res, 'Client home', {
    client: {
      id: client._id,
      name: client.name,
      city: client.city,
      proposalStatus: client.proposalStatus
    },
    coordinator: coordinator ? {
      name: coordinator.fullName,
      coordinatorCode: coordinator.coordinatorCode,
      city: coordinator.city,
      mobile: coordinator.mobile
    } : null,
    proposal: {
      proposalCity: client.proposalCity,
      proposalLocation: client.proposalLocation,
      proposalType: client.proposalType,
      proposalStatus: client.proposalStatus
    },
    timeline
  });
});

function clientProfileData(client) {
  return {
    id: client._id,
    name: client.name,
    city: client.city,
    proposalCity: client.proposalCity,
    proposalLocation: client.proposalLocation,
    proposalType: client.proposalType,
    mobile: client.mobile || client.user?.mobile,
    email: client.email || client.user?.email,
    hasProfilePhoto: Boolean(client.profilePhoto?.storageKey),
    liveLocationSharingEnabled: Boolean(client.liveLocationSharingEnabled)
  };
}

exports.profile = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  await client.populate('user', 'mobile email');
  return success(res, 'Client profile', clientProfileData(client));
});

exports.updateProfile = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  Object.assign(client, {
    name: req.body.name,
    city: req.body.city,
    proposalCity: req.body.proposalCity,
    proposalLocation: req.body.proposalLocation,
    proposalType: req.body.proposalType
  });
  await client.save();
  return success(res, 'Client profile updated', clientProfileData(client));
});

exports.profilePhotoFile = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  if (!client.profilePhoto?.storageKey) throw new AppError('Profile photo not found', 404, 'FILE_NOT_FOUND');
  const buffer = await storage.read(client.profilePhoto.storageKey);
  res.type(client.profilePhoto.mime || 'image/jpeg');
  res.set('Content-Disposition', `inline; filename="${path.basename(client.profilePhoto.originalName || 'profile.jpg')}"`);
  return res.send(buffer);
});

exports.updateProfilePhoto = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  if (!req.file) throw new AppError('A file is required', 400, 'FILE_REQUIRED');
  const saved = await storage.save(req.file);
  const previous = client.profilePhoto?.storageKey;
  try {
    client.profilePhoto = saved;
    await client.save();
  } catch (error) {
    await storage.delete(saved.storageKey).catch(() => {});
    throw error;
  }
  if (previous) await storage.delete(previous).catch(() => {});
  return success(res, 'Profile photo updated', { hasProfilePhoto: true });
});

exports.removeProfilePhoto = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  const previous = client.profilePhoto?.storageKey;
  client.profilePhoto = undefined;
  await client.save();
  if (previous) await storage.delete(previous).catch(() => {});
  return success(res, 'Profile photo removed', { hasProfilePhoto: false });
});

exports.startLiveLocation = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  client.liveLocationSharingEnabled = true;
  client.lastLocation = { ...req.body.location, capturedAt: new Date() };
  await client.save();
  return success(res, 'Live location sharing started', {
    enabled: true,
    latitude: client.lastLocation.latitude,
    longitude: client.lastLocation.longitude
  }, 201);
});

exports.updateLiveLocation = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  if (!client.liveLocationSharingEnabled) {
    throw new AppError('Live location sharing is not active.', 409, 'LOCATION_SHARING_INACTIVE');
  }
  client.lastLocation = { ...req.body, capturedAt: new Date() };
  await client.save();
  return success(res, 'Live location updated', {
    enabled: true,
    latitude: client.lastLocation.latitude,
    longitude: client.lastLocation.longitude
  });
});

exports.stopLiveLocation = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  client.liveLocationSharingEnabled = false;
  await client.save();
  return success(res, 'Live location sharing stopped', { enabled: false });
});

exports.proposal = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  return success(res, 'Client proposal', {
    client: client.name,
    city: client.city,
    proposalCity: client.proposalCity,
    proposalLocation: client.proposalLocation,
    proposalType: client.proposalType,
    proposalStatus: client.proposalStatus,
    addedBy: client.coordinator ? {
      name: client.coordinator.fullName,
      coordinatorCode: client.coordinator.coordinatorCode
    } : null,
    call: {
      status: client.callStatus,
      dueAt: client.callDueAt,
      dueInDays: callDueInDays(client),
      scheduledAt: client.callScheduledAt,
      callSlotRequestedAt: client.callSlotRequestedAt
    }
  });
});

exports.requestCallSlot = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  client.callSlotRequestedAt = new Date();
  await client.save();
  return success(res, 'Call slot request submitted', { requestedAt: client.callSlotRequestedAt });
});

exports.companyCredentials = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  const [credentials, requests] = await Promise.all([
    CompanyCredential.find({ coordinatorCanRequest: true }).select('key label file'),
    ShareRequest.find({ client: client._id }).select('items status')
  ]);
  const statusByKey = new Map();
  const statusPriority = { rejected: 0, pending: 1, approved: 2 };
  for (const request of requests) {
    for (const key of request.items) {
      const current = statusByKey.get(key);
      if (!current || statusPriority[request.status] > statusPriority[current]) {
        statusByKey.set(key, request.status);
      }
    }
  }
  return success(res, 'Requestable company information', {
    items: credentials.map((credential) => ({
      key: credential.key,
      label: credential.label,
      status: statusByKey.get(credential.key) || 'not_requested',
      hasFile: Boolean(credential.file?.storageKey || credential.file?.url)
    }))
  });
});

exports.createShareRequest = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  const items = [...new Set(req.body.items)];
  const credentials = await CompanyCredential.find({
    key: { $in: items },
    coordinatorCanRequest: true
  }).select('key');
  if (credentials.length !== items.length) {
    throw new AppError('One or more requested items cannot be shared', 400, 'INVALID_SHARE_ITEMS');
  }
  const existing = await ShareRequest.exists({
    client: client._id,
    status: { $in: ['pending', 'approved'] },
    items: { $in: items }
  });
  if (existing) {
    throw new AppError('A request is already pending or approved for this information', 409, 'DUPLICATE_REQUEST');
  }
  const request = await ShareRequest.create({
    ...(client.coordinator ? { coordinator: client.coordinator._id } : {}),
    client: client._id,
    items,
    status: 'pending'
  });
  await audit(req, 'SHARE_REQUESTED', 'ShareRequest', request._id, { items });
  return success(res, 'Company information requested', { request }, 201);
});

exports.sharedDocuments = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  const requests = await ShareRequest.find({ client: client._id }).select('items status');
  const statusByKey = new Map();
  for (const request of requests) {
    for (const key of request.items) {
      if (request.status === 'approved') statusByKey.set(key, 'available');
      else if (request.status === 'pending' && !statusByKey.has(key)) statusByKey.set(key, 'awaiting_admin');
      else if (request.status === 'rejected' && !statusByKey.has(key)) statusByKey.set(key, 'rejected');
    }
  }
  const credentials = await CompanyCredential.find({ key: { $in: [...statusByKey.keys()] } })
    .select('key label file');
  const items = credentials.map((credential) => ({
    key: credential.key,
    label: credential.label,
    status: statusByKey.get(credential.key),
    fileAvailable: statusByKey.get(credential.key) === 'available'
      && Boolean(credential.file?.storageKey || credential.file?.url),
    ...(statusByKey.get(credential.key) === 'available' && credential.file
      ? {
          fileName: credential.file.originalName,
          mimeType: credential.file.mime
        }
      : {})
  }));
  return success(res, 'Shared documents', { items });
});

exports.sharedDocumentFile = asyncHandler(async (req, res) => {
  const client = await ownClient(req.user._id);
  const approved = await ShareRequest.exists({
    client: client._id,
    status: 'approved',
    items: req.params.key
  });
  if (!approved) throw new AppError('Document is not available', 404, 'NOT_FOUND');
  const credential = await CompanyCredential.findOne({ key: req.params.key });
  if (!credential?.file?.storageKey) throw new AppError('Document file not found', 404, 'FILE_NOT_FOUND');
  const buffer = await storage.read(credential.file.storageKey);
  res.type(credential.file.mime);
  res.set('Content-Disposition', `attachment; filename="${path.basename(credential.file.originalName)}"`);
  return res.send(buffer);
});
