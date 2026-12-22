const path = require('path');
const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const Document = require('../Models/document.model');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const coordinatorMediaService = require('../Services/coordinator-media.service');
const CompanyCredential = require('../Models/company-credential.model');
const ShareRequest = require('../Models/share-request.model');
const Settings = require('../Models/settings.model');
const { getRequiredDocuments } = require('../Services/settings.service');
const AppError = require('../Utils/AppError');
const asyncHandler = require('../Utils/asyncHandler');
const { success } = require('../Utils/response');
const pagination = require('../Utils/pagination');
const storage = require('../Services/storage.service');
const audit = require('../Middleware/audit');
const { STATES } = require('../Config/constants');
const { normalizePhone } = require('../Utils/phone');
const liveLocation = require('../Services/live-location.service');
const { decrypt } = require('../Services/crypto.service');

async function getCoordinator(userId) {
  const coordinator = await Coordinator.findOne({ user: userId, status: 'active' }).populate('referralCode');
  if (!coordinator) throw new AppError('Coordinator profile not found', 404, 'NOT_FOUND');
  return coordinator;
}

exports.dashboard = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const [total, clients] = await Promise.all([
    Client.countDocuments({ coordinator: coordinator._id }),
    Client.find({ coordinator: coordinator._id }).sort({ createdAt: -1 }).limit(5).select('name city proposalCity proposalLocation proposalType proposalStatus')
  ]);
  return success(res, 'Coordinator dashboard', {
    profile: { name: coordinator.fullName, city: coordinator.city, coordinatorCode: coordinator.coordinatorCode },
    clientCount: total,
    clients
  });
});

exports.idCard = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  return success(res, 'Coordinator ID card', {
    name: coordinator.fullName,
    coordinatorCode: coordinator.coordinatorCode,
    city: coordinator.city,
    bloodGroup: coordinator.bloodGroup,
    operatingStates: coordinator.operatingStates,
    homeBase: coordinator.homeBase,
    mobile: coordinator.mobile,
    email: coordinator.email,
    referralCodeUsed: coordinator.referralCode?.code,
    status: coordinator.status,
    hasProfilePhoto: Boolean(coordinator.profilePhoto?.storageKey)
  });
});

function profileData(coordinator) {
  return {
    name: coordinator.fullName,
    coordinatorCode: coordinator.coordinatorCode,
    city: coordinator.city,
    bloodGroup: coordinator.bloodGroup,
    operatingStates: coordinator.operatingStates,
    homeBase: coordinator.homeBase,
    mobile: coordinator.mobile,
    email: coordinator.email,
    referralCodeUsed: coordinator.referralCode?.code,
    status: coordinator.status,
    hasProfilePhoto: Boolean(coordinator.profilePhoto?.storageKey),
    fatherName: coordinator.fatherName,
    dateOfBirth: coordinator.dateOfBirth?.toISOString().slice(0, 10),
    gender: coordinator.gender,
    maritalStatus: coordinator.maritalStatus,
    emergencyContactNumber: coordinator.emergencyContactNumber,
    permanentAddress: coordinator.permanentAddress,
    communicationAddress: coordinator.communicationAddress
  };
}

exports.profile = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  return success(res, 'Coordinator profile', profileData(coordinator));
});

exports.profilePhotoFile = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const photo = coordinator.profilePhoto;
  if (!photo?.storageKey) {
    throw new AppError('Profile photo not found', 404, 'FILE_NOT_FOUND');
  }
  const buffer = await storage.read(photo.storageKey);
  res.type(photo.mime);
  res.set('Content-Disposition', `inline; filename="${path.basename(photo.originalName)}"`);
  return res.send(buffer);
});

exports.updateProfilePhoto = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  if (!req.file) throw new AppError('A file is required', 400, 'FILE_REQUIRED');

  const saved = await storage.save(req.file);
  const previousStorageKey = coordinator.profilePhoto?.storageKey;
  try {
    coordinator.profilePhoto = saved;
    await coordinator.save();
  } catch (error) {
    try {
      await storage.delete(saved.storageKey);
    } catch (cleanupError) {
      console.error('Could not clean up an unlinked coordinator profile photo:', cleanupError.message);
    }
    throw error;
  }

  if (previousStorageKey) {
    try {
      await storage.delete(previousStorageKey);
    } catch (error) {
      console.error('Could not remove the replaced coordinator profile photo:', error.message);
    }
  }
  await audit(req, 'COORDINATOR_PROFILE_PHOTO_UPDATED', 'Coordinator', coordinator._id);
  return success(res, 'Profile photo updated', { hasProfilePhoto: true });
});

exports.removeProfilePhoto = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const previousStorageKey = coordinator.profilePhoto?.storageKey;
  if (!previousStorageKey) {
    return success(res, 'Profile photo removed', { hasProfilePhoto: false });
  }

  coordinator.profilePhoto = undefined;
  await coordinator.save();
  try {
    await storage.delete(previousStorageKey);
  } catch (error) {
    console.error('Could not remove the deleted coordinator profile photo:', error.message);
  }
  await audit(req, 'COORDINATOR_PROFILE_PHOTO_REMOVED', 'Coordinator', coordinator._id);
  return success(res, 'Profile photo removed', { hasProfilePhoto: false });
});

exports.updateProfile = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const emergencyContactNumber = normalizePhone(req.body.emergencyContactNumber);
  if (!emergencyContactNumber) {
    throw new AppError('Enter a valid 10-digit emergency contact number', 400, 'VALIDATION_ERROR');
  }
  const settings = await Settings.findOne({ key: 'main' });
  const allowedStates = settings?.allowedStates || STATES;
  const maxOperatingStates = settings?.maxOperatingStates || 4;
  if (req.body.operatingStates.length > maxOperatingStates
      || req.body.operatingStates.some((state) => !allowedStates.includes(state))) {
    throw new AppError('Select valid operating states within the allowed limit', 400, 'VALIDATION_ERROR');
  }

  coordinator.fullName = req.body.fullName;
  coordinator.fatherName = req.body.fatherName;
  coordinator.dateOfBirth = req.body.dateOfBirth;
  coordinator.gender = req.body.gender;
  coordinator.maritalStatus = req.body.maritalStatus || undefined;
  coordinator.bloodGroup = req.body.bloodGroup || undefined;
  coordinator.emergencyContactNumber = emergencyContactNumber;
  coordinator.permanentAddress = req.body.permanentAddress;
  coordinator.communicationAddress = req.body.communicationAddress;
  coordinator.city = req.body.city;
  coordinator.homeBase = req.body.city;
  coordinator.operatingStates = req.body.operatingStates;
  await coordinator.save();
  await audit(req, 'COORDINATOR_PROFILE_UPDATED', 'Coordinator', coordinator._id);
  return success(res, 'Coordinator profile updated', profileData(coordinator));
});

exports.scope = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const settings = await Settings.findOne({ key: 'main' });
  return success(res, 'Coordinator work scope', {
    approvedStates: coordinator.operatingStates,
    maxStates: settings?.maxOperatingStates || 4,
    scopeOfWorkText: settings?.scopeOfWorkText || ''
  });
});

exports.updateLocation = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const capturedAt = new Date();
  coordinator.lastLocation = {
    latitude: req.body.latitude,
    longitude: req.body.longitude,
    capturedAt
  };
  await coordinator.save();
  await audit(req, 'COORDINATOR_LOCATION_UPDATED', 'Coordinator', coordinator._id);
  return success(res, 'Current location saved', { capturedAt });
});

exports.startLiveLocation = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  coordinator.liveLocationSharingEnabled = true;
  coordinator.lastLocation = {
    ...req.body.location,
    capturedAt: new Date()
  };
  await coordinator.save();
  return success(
    res,
    'Live location sharing started',
    liveLocation.publicLocation(coordinator),
    201
  );
});

exports.updateLiveLocation = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  if (!coordinator.liveLocationSharingEnabled) {
    throw new AppError(
      'Live location sharing is not active. Turn it on again to continue.',
      409,
      'LOCATION_SHARING_INACTIVE'
    );
  }
  coordinator.lastLocation = {
    ...req.body,
    capturedAt: new Date()
  };
  await coordinator.save();
  return success(
    res,
    'Live location updated',
    liveLocation.publicLocation(coordinator)
  );
});

exports.stopLiveLocation = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  coordinator.liveLocationSharingEnabled = false;
  await coordinator.save();
  return success(res, 'Live location sharing stopped');
});

exports.documents = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const settings = await Settings.findOne({ key: 'main' });
  const types = getRequiredDocuments(settings);
  const docs = await Document.find({ coordinator: coordinator._id });
  const byType = new Map(docs.map((document) => [document.type, document]));
  return success(res, 'Coordinator documents', {
    items: types.map((type) => ({
      type,
      status: byType.get(type)?.status || 'missing',
      documentId: byType.get(type)?._id,
      fileName: byType.get(type)?.file?.originalName,
      reviewNote: byType.get(type)?.reviewNote
    }))
  });
});

exports.uploadDocument = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  if (!req.file) throw new AppError('A file is required', 400, 'FILE_REQUIRED');
  const saved = await storage.saveCloudinary(req.file);
  let previous;
  let document;
  try {
    previous = await Document.findOne({
      coordinator: coordinator._id,
      type: req.params.type
    });
    document = await Document.findOneAndUpdate(
      { coordinator: coordinator._id, type: req.params.type },
      { $set: { file: saved, status: 'uploaded', reviewedBy: undefined, reviewNote: undefined } },
      { new: true, upsert: true, runValidators: true, setDefaultsOnInsert: true }
    );
  } catch (error) {
    try {
      await storage.delete(saved.storageKey);
    } catch (cleanupError) {
      console.error('Could not clean up an unlinked coordinator document:', cleanupError.message);
    }
    throw error;
  }
  if (previous?.file?.storageKey) {
    try {
      await storage.delete(previous.file.storageKey);
    } catch (error) {
      console.error('Could not remove the replaced coordinator document:', error.message);
    }
  }
  await audit(req, 'DOCUMENT_UPLOADED', 'Document', document._id, { type: document.type });
  return success(res, 'Document uploaded', { id: document._id, type: document.type, status: document.status }, 201);
});

exports.documentFile = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const document = await Document.findOne({ coordinator: coordinator._id, type: req.params.type });
  if (!document?.file?.storageKey) throw new AppError('Document file not found', 404, 'FILE_NOT_FOUND');
  const buffer = await storage.read(document.file.storageKey);
  res.type(document.file.mime);
  res.set('Content-Disposition', `attachment; filename="${path.basename(document.file.originalName)}"`);
  return res.send(buffer);
});

exports.media = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const items = await CoordinatorMedia.find({ coordinator: coordinator._id })
    .sort({ createdAt: -1 })
    .select('uploadId kind file createdAt');
  return success(res, 'Coordinator media', {
    items: items.map((item) => ({
      id: item._id,
      uploadId: item.uploadId,
      kind: item.kind,
      file: item.file,
      createdAt: item.createdAt
    }))
  });
});

exports.uploadMedia = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const result = await coordinatorMediaService.saveCoordinatorMedia({
    coordinatorId: coordinator._id,
    uploadId: req.body?.uploadId,
    file: req.file,
    submittedName: req.body?.originalName
  });
  return success(
    res,
    'Coordinator media uploaded',
    {
      id: result.media._id,
      uploadId: result.media.uploadId,
      kind: result.media.kind,
      file: result.media.file
    },
    result.created ? 201 : 200
  );
});

exports.mediaFile = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const media = await CoordinatorMedia.findOne({
    _id: req.params.id,
    coordinator: coordinator._id
  });
  if (!media?.file?.storageKey) {
    throw new AppError('Coordinator media file not found', 404, 'FILE_NOT_FOUND');
  }
  const buffer = await storage.read(media.file.storageKey);
  res.type(media.file.mime);
  const disposition = media.kind === 'image' ? 'inline' : 'attachment';
  res.set(
    'Content-Disposition',
    `${disposition}; filename="${path.basename(media.file.originalName)}"`
  );
  return res.send(buffer);
});

exports.credentials = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const [items, requests] = await Promise.all([
    CompanyCredential.find({}).select('key label valueEncrypted valueMasked coordinatorCanRequest file'),
    ShareRequest.find({ coordinator: coordinator._id, client: null }).select('items status')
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
  return success(res, 'Company credentials', {
    items: items.map((item) => {
      const requestStatus = statusByKey.get(item.key) || 'not_requested';
      const approved = requestStatus === 'approved';
      return {
        key: item.key,
        label: item.label,
        value: approved && item.valueEncrypted
          ? decrypt(item.valueEncrypted)
          : item.valueMasked,
        locked: !approved,
        requestStatus,
        coordinatorCanRequest: item.coordinatorCanRequest,
        hasFile: Boolean(item.file?.storageKey || item.file?.url),
        ...(approved && item.file ? {
          fileName: item.file.originalName,
          mimeType: item.file.mime
        } : {})
      };
    })
  });
});

exports.createShareRequest = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const items = [...new Set(req.body.items)];
  const credentials = await CompanyCredential.find({ key: { $in: items } }).select('key coordinatorCanRequest');
  if (credentials.length !== items.length || credentials.some((item) => !item.coordinatorCanRequest)) {
    throw new AppError('One or more requested credentials cannot be shared', 400, 'INVALID_SHARE_ITEMS');
  }
  const existing = await ShareRequest.exists({
    coordinator: coordinator._id,
    client: null,
    status: { $in: ['pending', 'approved'] },
    items: { $in: items }
  });
  if (existing) {
    throw new AppError('A request is already pending or approved for this information', 409, 'DUPLICATE_REQUEST');
  }
  const request = await ShareRequest.create({
    coordinator: coordinator._id,
    items,
    status: 'pending'
  });
  await audit(req, 'SHARE_REQUESTED', 'ShareRequest', request._id, { items });
  return success(res, 'Share request submitted', { request }, 201);
});

exports.credentialFile = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const approved = await ShareRequest.exists({
    coordinator: coordinator._id,
    client: null,
    status: 'approved',
    items: req.params.key
  });
  if (!approved) {
    throw new AppError('Company information is not available', 404, 'NOT_FOUND');
  }
  const credential = await CompanyCredential.findOne({ key: req.params.key });
  if (!credential?.file?.storageKey) {
    throw new AppError('Company credential file not found', 404, 'FILE_NOT_FOUND');
  }
  const buffer = await storage.read(credential.file.storageKey);
  const fileName = path.basename(credential.file.originalName || req.params.key)
    .replace(/["\r\n]/g, '');
  res.type(credential.file.mime || 'application/octet-stream');
  res.set('Content-Disposition', `attachment; filename="${fileName}"`);
  return res.send(buffer);
});

exports.shareRequests = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const { page, limit, skip } = pagination(req.query);
  const filter = { coordinator: coordinator._id };
  const [items, total] = await Promise.all([
    ShareRequest.find(filter).populate('client', 'name city').sort({ createdAt: -1 }).skip(skip).limit(limit),
    ShareRequest.countDocuments(filter)
  ]);
  return success(res, 'Share requests', { items, page, limit, total });
});

exports.shareRequestsEvents = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache');
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('X-Accel-Buffering', 'no');
  res.flushHeaders();

  let closed = false;
  let previous = '';
  const sendCurrentRequests = async () => {
    if (closed) return;
    const items = await ShareRequest.find({ coordinator: coordinator._id })
      .populate('client', 'name city')
      .sort({ createdAt: -1 })
      .limit(100);
    const payload = JSON.stringify({ items });
    if (payload !== previous) {
      previous = payload;
      res.write(`data: ${payload}\n\n`);
    }
  };

  await sendCurrentRequests();
  const timer = setInterval(sendCurrentRequests, 3000);
  req.on('close', () => {
    closed = true;
    clearInterval(timer);
  });
});

exports.listClients = asyncHandler(async (req, res) => {
  const coordinator = await getCoordinator(req.user._id);
  const { page, limit, skip } = pagination(req.query);
  const filter = { coordinator: coordinator._id };
  if (req.query.search) filter.name = { $regex: escapeRegex(req.query.search), $options: 'i' };
  const [items, total] = await Promise.all([
    Client.find(filter).populate('user', 'mobile email').sort({ createdAt: -1 }).skip(skip).limit(limit),
    Client.countDocuments(filter)
  ]);
  return success(res, 'Coordinator clients', { items: items.map(safeClient), page, limit, total });
});

function safeClient(client) {
  const item = client.toObject();
  const user = client.user;
  if (!item.mobile && typeof user?.mobile === 'string') item.mobile = user.mobile;
  if (!item.email && typeof user?.email === 'string') item.email = user.email;
  if (user?._id) item.user = user._id;
  return item;
}

function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
