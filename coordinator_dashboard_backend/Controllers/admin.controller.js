const path = require('path');
const mongoose = require('mongoose');
const User = require('../Models/user.model');
const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const ClientContact = require('../Models/client-contact.model');
const ReferralCode = require('../Models/referral.model');
const Document = require('../Models/document.model');
const Contact = require('../Models/contact.model');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const ShareRequest = require('../Models/share-request.model');
const CompanyCredential = require('../Models/company-credential.model');
const EmailLog = require('../Models/email-log.model');
const DirectDeal = require('../Models/direct-deal.model');
const Settings = require('../Models/settings.model');
const { getRequiredDocuments } = require('../Services/settings.service');
const AppError = require('../Utils/AppError');
const asyncHandler = require('../Utils/asyncHandler');
const { success } = require('../Utils/response');
const pagination = require('../Utils/pagination');
const { normalizePhone } = require('../Utils/phone');
const { encrypt, decrypt } = require('../Services/crypto.service');
const adminEvents = require('../Services/admin-events.service');
const { maskValue } = require('../Utils/mask');
const { referralCode } = require('../Services/idGenerator.service');
const storage = require('../Services/storage.service');
const emailService = require('../Services/email.service');
const adminAccounts = require('../Services/admin-account.service');
const { revokeAllRefreshTokens } = require('../Services/tokens.service');

exports.events = (req, res) => {
  res.setHeader('Content-Type', 'text/event-stream');
  res.setHeader('Cache-Control', 'no-cache, no-transform');
  res.setHeader('Connection', 'keep-alive');
  res.setHeader('X-Accel-Buffering', 'no');
  res.flushHeaders();

  let closed = false;
  let heartbeat;
  let unsubscribe = () => {};
  const close = () => {
    if (closed) return;
    closed = true;
    clearInterval(heartbeat);
    unsubscribe();
  };
  res.on('close', close);
  heartbeat = setInterval(() => {
    if (!closed) res.write(': keep-alive\n\n');
  }, 25000);
  unsubscribe = adminEvents.subscribe((event) => {
    if (closed) return;
    res.write(`data: ${JSON.stringify(event)}\n\n`);
    if (event.type === 'error') res.end();
  });
  if (closed) unsubscribe();
};
const audit = require('../Middleware/audit');
const env = require('../Config/env');
const liveLocation = require('../Services/live-location.service');

const DOCUMENT_LABELS = {
  signed_agreement: 'Signed agreement',
  educational_certificate: 'Educational certificate',
  gst_professional_certificate: 'GST/professional certificate'
};

async function coordinatorsMissingDocuments(settings, coordinators) {
  const required = getRequiredDocuments(settings);
  const documents = await Document.find({
    coordinator: { $in: coordinators.map((item) => item._id) },
    type: { $in: required },
    status: { $in: ['uploaded', 'verified'] }
  }).select('coordinator type');
  const completeByCoordinator = new Map();
  for (const document of documents) {
    const coordinatorId = document.coordinator.toString();
    if (!completeByCoordinator.has(coordinatorId)) completeByCoordinator.set(coordinatorId, new Set());
    completeByCoordinator.get(coordinatorId).add(document.type);
  }
  return coordinators.map((coordinator) => ({
    coordinator,
    missingDocuments: required.filter(
      (type) => !completeByCoordinator.get(coordinator._id.toString())?.has(type)
    )
  })).filter((item) => item.missingDocuments.length);
}

exports.liveLocations = asyncHandler(async (_req, res) => {
  const [coordinators, clients] = await Promise.all([
    Coordinator.find({
    status: 'active',
    liveLocationSharingEnabled: true
    })
    .select('coordinatorCode fullName lastLocation')
    .sort({ 'lastLocation.capturedAt': -1 }),
    Client.find({ liveLocationSharingEnabled: true })
      .select('name lastLocation')
      .sort({ 'lastLocation.capturedAt': -1 })
  ]);
  return success(res, 'Active coordinator locations', {
    items: [
      ...coordinators.map((coordinator) => liveLocation.publicLocation(coordinator)).filter(Boolean),
      ...clients.map((client) => liveLocation.publicClientLocation(client)).filter(Boolean)
    ]
  });
});

exports.dashboardSummary = asyncHandler(async (_req, res) => {
  const startOfWeek = new Date();
  startOfWeek.setDate(startOfWeek.getDate() - 7);
  const [totalCoordinators, activeCoordinators, verifiedThisWeek, totalClients, awaitingReferral] = await Promise.all([
    Coordinator.countDocuments(),
    Coordinator.countDocuments({ status: 'active' }),
    Coordinator.countDocuments({ status: 'active', activatedAt: { $gte: startOfWeek } }),
    Client.countDocuments(),
    Coordinator.countDocuments({ status: 'pending_referral' })
  ]);
  const avgClientsPerCoordinator = totalCoordinators
    ? Number((totalClients / totalCoordinators).toFixed(1))
    : 0;
  return success(res, 'Admin dashboard summary', {
    totalCoordinators,
    activeCoordinators,
    verifiedThisWeek,
    totalClients,
    avgClientsPerCoordinator,
    awaitingReferral
  });
});

exports.actionQueue = asyncHandler(async (_req, res) => {
  const [applicants, shares, deals, callSlots] = await Promise.all([
    Coordinator.find({ status: 'pending_referral' }).sort({ createdAt: -1 }).limit(10),
    ShareRequest.find({ status: 'pending' })
      .populate('client', 'name')
      .populate('coordinator', 'fullName coordinatorCode')
      .sort({ createdAt: -1 })
      .limit(10),
    Client.find({ 'directDeal.status': { $in: ['overlap', 'under_review'] } }).sort({ createdAt: -1 }).limit(10),
    Client.find({ callSlotRequestedAt: { $exists: true }, callStatus: { $nin: ['scheduled', 'done'] } }).sort({ callSlotRequestedAt: -1 }).limit(10)
  ]);
  const items = [
    ...applicants.map((item) => ({
      type: 'referral',
      title: 'Signup awaiting referral code',
      entityId: item._id,
      actionLabel: 'Review'
    })),
    ...shares.map((item) => ({
      type: 'share',
      title: 'Credential share request',
      subtitle: `${item.client?.name || `${item.coordinator?.fullName || 'Coordinator'} (own account)`} · ${item.items.join(', ')}`,
      entityId: item._id,
      actionLabel: 'Review'
    })),
    ...deals.map((item) => ({
      type: 'direct_deal',
      title: 'Direct-deal overlap to review',
      subtitle: item.name,
      entityId: item._id,
      actionLabel: 'Review'
    })),
    ...callSlots.map((item) => ({
      type: 'call_slot',
      title: 'Call-slot request',
      subtitle: item.name,
      entityId: item._id,
      actionLabel: 'Schedule'
    }))
  ];
  return success(res, 'Admin action queue', { items });
});

exports.funnel = asyncHandler(async (_req, res) => {
  const referralCodesIssued = await Coordinator.countDocuments({
    status: { $in: ['referral_sent', 'active', 'suspended'] }
  });
  return success(res, 'Referral progress', { referralCodesIssued });
});

exports.referralRequests = asyncHandler(async (req, res) => {
  const { page, limit, skip } = pagination(req.query);
  const filter = req.query.status === 'referral_sent'
    ? { status: 'referral_sent' }
    : { status: 'pending_referral' };
  const clientFilter = {
    coordinator: { $exists: false },
    ...(req.query.status === 'referral_sent'
      ? { referralStatus: 'referral_sent' }
      : { referralStatus: 'pending_referral' })
  };
  const [coordinators, coordinatorTotal, clients, clientTotal] = await Promise.all([
    Coordinator.find(filter)
      .select('fullName mobile email city createdAt')
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(limit),
    Coordinator.countDocuments(filter),
    Client.find(clientFilter)
      .select('name mobile email city createdAt')
      .sort({ createdAt: -1 })
      .skip(skip)
      .limit(limit),
    Client.countDocuments(clientFilter)
  ]);
  return success(res, 'Referral requests', {
    items: [
      ...coordinators.map((item) => ({ ...item.toObject(), role: 'coordinator' })),
      ...clients.map((item) => ({ ...item.toObject(), role: 'client', fullName: item.name }))
    ].sort((a, b) => new Date(b.createdAt) - new Date(a.createdAt)).slice(skip, skip + limit),
    page,
    limit,
    total: coordinatorTotal + clientTotal,
    emailDeliveryConfigured: emailService.isConfigured()
  });
});

exports.issueForCoordinator = asyncHandler(async (req, res) => {
  const coordinator = await Coordinator.findById(req.params.coordinatorId);
  if (!coordinator) throw new AppError('Coordinator not found', 404, 'NOT_FOUND');
  if (!['pending_referral', 'referral_sent'].includes(coordinator.status)) {
    throw new AppError('Referral cannot be issued for this coordinator', 400, 'INVALID_STATUS');
  }
  if (!coordinator.email) {
    throw new AppError('Coordinator email is missing', 422, 'EMAIL_REQUIRED');
  }
  if (!emailService.isConfigured()) {
    throw new AppError('Email delivery is not configured on the server', 503, 'EMAIL_NOT_CONFIGURED');
  }
  const referral = await createReferral({
    city: coordinator.city,
    applicant: coordinator._id,
    forMobile: coordinator.mobile,
    issuedBy: req.user._id
  });
  try {
    await emailService.sendReferralCode(coordinator.email, coordinator.fullName, referral.code, {
      triggeredBy: req.user._id
    });
  } catch (error) {
    try {
      await ReferralCode.updateOne(
        { _id: referral._id, status: 'unused' },
        { $set: { status: 'revoked' } }
      );
    } catch (cleanupError) {
      console.error('Failed to revoke an undelivered referral code', cleanupError.code || cleanupError.name);
    }
    throw error;
  }
  await revokePreviousReferral(coordinator, referral._id);
  coordinator.referralCode = referral._id;
  coordinator.status = 'referral_sent';
  await coordinator.save();
  await audit(req, 'REFERRAL_ISSUED', 'ReferralCode', referral._id, { coordinatorId: coordinator._id });
  return success(res, 'Referral code issued', {
    id: referral._id,
    recipientEmail: coordinator.email,
    expiresAt: referral.expiresAt
  }, 201);
});

exports.issueReferral = asyncHandler(async (req, res) => {
  if (req.body.role === 'client') {
    const email = req.body.email?.toLowerCase();
    const client = await Client.findOne({
      coordinator: { $exists: false },
      $or: [{ email }, { 'user.email': email }]
    });
    if (!client) throw new AppError('Client application not found', 404, 'NOT_FOUND');
    if (!email) throw new AppError('Applicant email is required', 422, 'EMAIL_REQUIRED');
    if (!emailService.isConfigured()) {
      throw new AppError('Email delivery is not configured on the server', 503, 'EMAIL_NOT_CONFIGURED');
    }
    const created = await createReferral({
      city: req.body.city || 'Delhi',
      forEmail: email,
      targetRole: 'client',
      applicantClient: client._id,
      issuedBy: req.user._id
    });
    try {
      await emailService.sendReferralCode(email, req.body.name || 'Client applicant', created.code, {
        recipientType: 'applicant',
        triggeredBy: req.user._id
      });
    } catch (error) {
      await ReferralCode.updateOne({ _id: created._id, status: 'unused' }, { $set: { status: 'revoked' } });
      throw error;
    }
    await ReferralCode.updateMany(
      { forEmail: email, targetRole: 'client', status: 'unused', _id: { $ne: created._id } },
      { $set: { status: 'revoked' } }
    );
    client.referralCode = created._id;
    client.referralStatus = 'referral_sent';
    await client.save();
    await audit(req, 'CLIENT_REFERRAL_ISSUED', 'ReferralCode', created._id);
    return success(res, 'Client referral code issued', {
      id: created._id,
      recipientEmail: email,
      expiresAt: created.expiresAt
    }, 201);
  }
  let coordinator;
  if (req.body.applicantId) {
    coordinator = await Coordinator.findById(req.body.applicantId);
    if (!coordinator) throw new AppError('Applicant not found', 404, 'NOT_FOUND');
    if (!['pending_referral', 'referral_sent'].includes(coordinator.status)) {
      throw new AppError('Referral cannot be issued for this coordinator', 400, 'INVALID_STATUS');
    }
  }
  const mobile = req.body.mobile ? normalizePhone(req.body.mobile) : coordinator?.mobile;
  if (req.body.mobile && !mobile) throw new AppError('Invalid mobile number', 400, 'VALIDATION_ERROR');
  const email = coordinator?.email || req.body.email?.toLowerCase();
  if (!email) throw new AppError('Applicant email is required', 422, 'EMAIL_REQUIRED');
  if (!emailService.isConfigured()) {
    throw new AppError('Email delivery is not configured on the server', 503, 'EMAIL_NOT_CONFIGURED');
  }
  const recipientName = req.body.name || coordinator?.fullName || 'Applicant';
  const created = await createReferral({
    city: coordinator?.city || req.body.city || 'Delhi',
    applicant: coordinator?._id,
    forMobile: mobile,
    issuedBy: req.user._id
  });
  try {
    await emailService.sendReferralCode(email, recipientName, created.code, {
      recipientType: coordinator ? 'coordinator' : 'applicant',
      triggeredBy: req.user._id
    });
  } catch (error) {
    await ReferralCode.updateOne(
      { _id: created._id, status: 'unused' },
      { $set: { status: 'revoked' } }
    );
    throw error;
  }
  if (coordinator) await revokePreviousReferral(coordinator);
  else if (mobile) {
    await ReferralCode.updateMany(
      { forMobile: mobile, status: 'unused' },
      { $set: { status: 'revoked' } }
    );
  }
  if (coordinator) {
    coordinator.referralCode = created._id;
    coordinator.status = 'referral_sent';
    await coordinator.save();
  }
  await audit(req, 'REFERRAL_ISSUED', 'ReferralCode', created._id);
  return success(res, 'Referral code issued', {
    id: created._id,
    recipientEmail: email,
    forMobile: created.forMobile,
    expiresAt: created.expiresAt
  }, 201);
});

exports.referrals = asyncHandler(async (req, res) => {
  await ReferralCode.updateMany(
    { status: 'unused', expiresAt: { $lte: new Date() } },
    { $set: { status: 'expired' } }
  );
  const { page, limit, skip } = pagination(req.query);
  const filter = req.query.status ? { status: req.query.status } : {};
  const [items, total] = await Promise.all([
    ReferralCode.find(filter).populate('applicant', 'fullName mobile city').sort({ createdAt: -1 }).skip(skip).limit(limit),
    ReferralCode.countDocuments(filter)
  ]);
  return success(res, 'Referral history', { items, page, limit, total });
});

exports.revokeReferral = asyncHandler(async (req, res) => {
  const referral = await ReferralCode.findById(req.params.id);
  if (!referral) throw new AppError('Referral code not found', 404, 'NOT_FOUND');
  if (referral.status !== 'unused') throw new AppError('Only unused referrals can be revoked', 409, 'INVALID_STATUS');
  referral.status = 'revoked';
  await referral.save();
  if (referral.applicant) {
    await Coordinator.updateOne(
      { _id: referral.applicant, referralCode: referral._id },
      { $set: { status: 'pending_referral' }, $unset: { referralCode: 1 } }
    );
  }
  await audit(req, 'REFERRAL_REVOKED', 'ReferralCode', referral._id);
  return success(res, 'Referral code revoked', { id: referral._id });
});

exports.coordinators = asyncHandler(async (req, res) => {
  const { page, limit, skip } = pagination(req.query);
  const filter = {};
  if (req.query.status) filter.status = req.query.status;
  if (req.query.search) {
    const regex = new RegExp(escapeRegex(req.query.search), 'i');
    filter.$or = [{ fullName: regex }, { coordinatorCode: regex }, { city: regex }];
  }
  const [items, total, settings] = await Promise.all([
    Coordinator.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    Coordinator.countDocuments(filter),
    Settings.findOne({ key: 'main' })
  ]);
  const documents = await Document.find({ coordinator: { $in: items.map((item) => item._id) } }).select('coordinator type status');
  const documentStatus = new Map();
  for (const document of documents) {
    if (!documentStatus.has(document.coordinator.toString())) documentStatus.set(document.coordinator.toString(), new Map());
    documentStatus.get(document.coordinator.toString()).set(document.type, document.status);
  }
  const withStatus = items.map((item) => ({
    ...item.toObject(),
    kycStatus: getRequiredDocuments(settings).every((type) =>
        ['uploaded', 'verified'].includes(documentStatus.get(item._id.toString())?.get(type)))
      ? 'verified'
      : 'pending_docs'
  }));
  return success(res, 'Coordinators', {
    items: withStatus,
    page,
    limit,
    total,
    emailDeliveryConfigured: emailService.isConfigured()
  });
});

exports.coordinatorDetail = asyncHandler(async (req, res) => {
  const coordinator = await Coordinator.findById(req.params.id)
    .populate('referralCode')
    .populate('user', 'status');
  if (!coordinator) throw new AppError('Coordinator not found', 404, 'NOT_FOUND');
  const [documents, shares, connectedClients, contacts, contactCount, media] = await Promise.all([
    Document.find({ coordinator: coordinator._id }),
    ShareRequest.find({ coordinator: coordinator._id }).populate('client', 'name'),
    Client.find({ coordinator: coordinator._id })
      .populate('user', 'userId mobile email')
      .sort({ createdAt: -1 }),
    Contact.find({ coordinator: coordinator._id }).sort({ createdAt: -1 }).select('name phone createdAt'),
    Contact.countDocuments({ coordinator: coordinator._id }),
    CoordinatorMedia.find({ coordinator: coordinator._id }).sort({ createdAt: -1 }).limit(100)
      .select('kind file.url file.originalName file.mime createdAt')
  ]);
  return success(res, 'Coordinator profile', {
    idCard: {
      name: coordinator.fullName,
      coordinatorCode: coordinator.coordinatorCode,
      bloodGroup: coordinator.bloodGroup,
      operatingStates: coordinator.operatingStates,
      homeBase: coordinator.homeBase,
      mobile: coordinator.mobile,
      email: coordinator.email,
      status: coordinator.status
    },
    location: {
      city: coordinator.city,
      homeBase: coordinator.homeBase,
      permanentAddress: coordinator.permanentAddress,
      communicationAddress: coordinator.communicationAddress,
      liveLocationSharingEnabled: coordinator.liveLocationSharingEnabled,
      lastLocation: coordinator.lastLocation
    },
    scope: {
      city: coordinator.city
    },
    documents: documents.map((item) => ({ id: item._id, type: item.type, status: item.status, file: item.file, reviewNote: item.reviewNote })),
    contacts: {
      items: contacts.map((item) => ({ id: item._id, name: item.name, phone: item.phone, createdAt: item.createdAt })),
      total: contactCount
    },
    media: media.map((item) => ({
      id: item._id,
      kind: item.kind,
      url: item.file?.url,
      originalName: item.file?.originalName,
      mime: item.file?.mime,
      createdAt: item.createdAt
    })),
    shareRequests: shares,
    connectedClients: connectedClients.map((client) => ({
      id: client._id,
      name: client.name,
      userId: client.user?.userId,
      mobile: client.mobile || client.user?.mobile,
      email: client.email || client.user?.email,
      city: client.city,
      proposalCity: client.proposalCity,
      proposalLocation: client.proposalLocation,
      proposalType: client.proposalType,
      proposalStatus: client.proposalStatus,
      callStatus: client.callStatus,
      createdAt: client.createdAt
    })),
    clientCount: connectedClients.length,
    status: coordinator.status,
    accountStatus: coordinator.user?.status || 'disabled',
    emailDeliveryConfigured: emailService.isConfigured()
  });
});

exports.updateCoordinatorStatus = asyncHandler(async (req, res) => {
  const coordinator = await Coordinator.findById(req.params.id);
  if (!coordinator) throw new AppError('Coordinator not found', 404, 'NOT_FOUND');
  if (req.body.status === 'active'
      && (!coordinator.referralCode
        || !await ReferralCode.exists({ _id: coordinator.referralCode, status: 'used' }))) {
    throw new AppError('A valid referral code is required before activation', 409, 'REFERRAL_VERIFICATION_REQUIRED');
  }
  coordinator.status = req.body.status;
  await coordinator.save();
  if (coordinator.status !== 'active') {
    await User.updateOne(
      { _id: coordinator.user },
      { $set: { status: 'disabled' } }
    );
    await revokeAllRefreshTokens(coordinator.user);
  }
  await audit(req, 'COORDINATOR_STATUS_UPDATED', 'Coordinator', coordinator._id, { status: coordinator.status });
  return success(res, 'Coordinator status updated', { id: coordinator._id, status: coordinator.status });
});

exports.updateCoordinatorAccountStatus = asyncHandler(async (req, res) => {
  const coordinator = await Coordinator.findById(req.params.id);
  if (!coordinator) throw new AppError('Coordinator not found', 404, 'NOT_FOUND');
  const user = await User.findOne({ _id: coordinator.user, role: 'coordinator' });
  if (!user) throw new AppError('Coordinator login account not found', 409, 'ACCOUNT_NOT_FOUND');
  user.status = req.body.status;
  await user.save();
  if (user.status === 'disabled') await revokeAllRefreshTokens(user._id);
  await audit(req, 'COORDINATOR_ACCOUNT_STATUS_UPDATED', 'Coordinator', coordinator._id, {
    accountStatus: user.status
  });
  return success(res, 'Coordinator account status updated', {
    id: coordinator._id,
    status: user.status
  });
});

exports.deleteCoordinatorAccount = asyncHandler(async (req, res) => {
  const deleted = await adminAccounts.deleteCoordinatorAccount(req.params.id);
  await audit(req, 'COORDINATOR_ACCOUNT_DELETED', 'Coordinator', deleted.id, {
    name: deleted.name
  });
  return success(res, 'Coordinator account deleted', deleted);
});

exports.reviewDocument = asyncHandler(async (req, res) => {
  const document = await Document.findOne({ coordinator: req.params.id, type: req.params.type });
  if (!document) throw new AppError('Document not found', 404, 'NOT_FOUND');
  document.status = req.params.decision === 'verify' ? 'verified' : 'rejected';
  document.reviewedBy = req.user._id;
  document.reviewNote = req.body.note;
  await document.save();
  await audit(req, document.status === 'verified' ? 'DOC_VERIFIED' : 'DOC_REJECTED', 'Document', document._id);
  return success(res, `Document ${document.status}`, { id: document._id, status: document.status });
});

exports.coordinatorDocumentFile = asyncHandler(async (req, res) => {
  const document = await Document.findOne({ coordinator: req.params.id, type: req.params.type });
  if (!document?.file?.storageKey) throw new AppError('Document file not found', 404, 'FILE_NOT_FOUND');
  const buffer = await storage.read(document.file.storageKey);
  res.type(document.file.mime);
  res.set('Content-Disposition', `inline; filename="${require('path').basename(document.file.originalName)}"`);
  return res.send(buffer);
});

exports.remindCoordinator = asyncHandler(async (req, res) => {
  const coordinator = await Coordinator.findById(req.params.id);
  if (!coordinator) throw new AppError('Coordinator not found', 404, 'NOT_FOUND');
  if (!coordinator.email) throw new AppError('Coordinator email is missing', 422, 'EMAIL_REQUIRED');
  await emailService.sendCoordinatorReminder(coordinator.email, coordinator.fullName, {
    triggeredBy: req.user._id
  });
  await audit(req, 'COORDINATOR_REMINDER_SENT', 'Coordinator', coordinator._id);
  return success(res, 'Email reminder sent', { recipientEmail: coordinator.email });
});

exports.clients = asyncHandler(async (req, res) => {
  const { page, limit, skip } = pagination(req.query);
  const filter = {};
  if (req.query.search) {
    const search = new RegExp(escapeRegex(req.query.search), 'i');
    const matchingCoordinators = await Coordinator.find({
      $or: [{ fullName: search }, { coordinatorCode: search }]
    }).select('_id');
    filter.$or = [
      { name: search },
      { city: search },
      { proposalLocation: search },
      { coordinator: { $in: matchingCoordinators.map((item) => item._id) } }
    ];
  }
  if (req.query.directDeal) filter['directDeal.status'] = req.query.directDeal;
  if (req.query.call) filter.callStatus = req.query.call;
  const [items, total] = await Promise.all([
    Client.find(filter).populate('coordinator', 'fullName coordinatorCode city').sort({ createdAt: -1 }).skip(skip).limit(limit),
    Client.countDocuments(filter)
  ]);
  return success(res, 'Clients', { items, page, limit, total });
});

exports.clientDetail = asyncHandler(async (req, res) => {
  const client = await Client.findById(req.params.id)
    .populate('coordinator', 'fullName coordinatorCode city')
    .populate('user', 'userId email mobile status lastLoginAt');
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  const contacts = await ClientContact.find({ client: client._id }).sort({ name: 1, phone: 1 });
  return success(res, 'Client details', {
    client,
    contacts: contacts.map((item) => ({
      id: item._id,
      name: item.name,
      phone: item.phone,
      createdAt: item.createdAt
    }))
  });
});

exports.updateClientAccountStatus = asyncHandler(async (req, res) => {
  const client = await Client.findById(req.params.id);
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  const user = await User.findOne({ _id: client.user, role: 'client' });
  if (!user) throw new AppError('Client login account not found', 409, 'ACCOUNT_NOT_FOUND');
  user.status = req.body.status;
  await user.save();
  if (user.status === 'disabled') await revokeAllRefreshTokens(user._id);
  await audit(req, 'CLIENT_ACCOUNT_STATUS_UPDATED', 'Client', client._id, {
    accountStatus: user.status
  });
  return success(res, 'Client account status updated', {
    id: client._id,
    status: user.status
  });
});

exports.deleteClientAccount = asyncHandler(async (req, res) => {
  const deleted = await adminAccounts.deleteClientAccount(req.params.id);
  await audit(req, 'CLIENT_ACCOUNT_DELETED', 'Client', deleted.id, {
    name: deleted.name
  });
  return success(res, 'Client account deleted', deleted);
});

exports.updateDirectDeal = asyncHandler(async (req, res) => {
  const client = await Client.findById(req.params.id);
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  client.directDeal = {
    ...client.directDeal,
    status: req.body.status,
    incentiveReduced: req.body.incentiveReduced,
    reason: 'manual',
    note: req.body.note
  };
  await client.save();
  await audit(req, 'DIRECT_DEAL_REVIEWED', 'Client', client._id, { status: client.directDeal.status });
  return success(res, 'Direct-deal status updated', { directDeal: client.directDeal });
});

exports.updateCall = asyncHandler(async (req, res) => {
  const client = await Client.findById(req.params.id);
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  client.callStatus = req.body.callStatus;
  client.callScheduledAt = req.body.callScheduledAt;
  if (req.body.callStatus === 'done') client.callDoneAt = new Date();
  await client.save();
  await audit(req, 'CALL_STATUS_UPDATED', 'Client', client._id, { status: client.callStatus });
  return success(res, 'Call status updated', { callStatus: client.callStatus, callScheduledAt: client.callScheduledAt });
});

exports.updateProposal = asyncHandler(async (req, res) => {
  const client = await Client.findById(req.params.id);
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  Object.assign(client, req.body);
  await client.save();
  await audit(req, 'PROPOSAL_UPDATED', 'Client', client._id, req.body);
  return success(res, 'Proposal updated', { proposalStatus: client.proposalStatus, agreementStatus: client.agreementStatus });
});

exports.shares = asyncHandler(async (req, res) => {
  const { page, limit, skip } = pagination(req.query);
  const filter = req.query.status ? { status: req.query.status } : {};
  const [items, total] = await Promise.all([
    ShareRequest.find(filter).populate('coordinator', 'fullName coordinatorCode').populate('client', 'name city').sort({ createdAt: -1 }).skip(skip).limit(limit),
    ShareRequest.countDocuments(filter)
  ]);
  return success(res, 'Share requests', { items, page, limit, total });
});

exports.decideShare = asyncHandler(async (req, res) => {
  const share = await ShareRequest.findById(req.params.id);
  if (!share) throw new AppError('Share request not found', 404, 'NOT_FOUND');
  if (share.status !== 'pending') throw new AppError('Share request already decided', 409, 'INVALID_STATUS');
  share.status = req.params.decision === 'approve' ? 'approved' : 'rejected';
  share.decidedBy = req.user._id;
  share.decidedAt = new Date();
  share.rejectReason = req.body.reason;
  await share.save();
  await audit(req, share.status === 'approved' ? 'SHARE_APPROVED' : 'SHARE_REJECTED', 'ShareRequest', share._id);
  return success(res, `Share request ${share.status}`, { id: share._id, status: share.status });
});

exports.emailTriggers = asyncHandler(async (_req, res) => {
  const emailFilter = { $type: 'string', $ne: '' };
  const callDueFilter = {
    email: emailFilter,
    callStatus: { $in: ['pending', 'due'] },
    callDueAt: { $lte: new Date(Date.now() + 3 * 86400000) }
  };
  const [settings, activeCoordinators, callDue] = await Promise.all([
    Settings.findOne({ key: 'main' }),
    Coordinator.find({ status: 'active', email: emailFilter }).select('_id'),
    Client.countDocuments(callDueFilter)
  ]);
  const missing = await coordinatorsMissingDocuments(settings, activeCoordinators);
  return success(res, 'Email triggers', {
    emailDeliveryConfigured: emailService.isConfigured(),
    items: [
      { key: 'missing_certificate', label: 'Missing coordinator documents', count: missing.length },
      { key: 'call_due', label: '15-day conference call due', count: callDue }
    ]
  });
});

exports.sendEmailTrigger = asyncHandler(async (req, res) => {
  if (!['missing_certificate', 'call_due'].includes(req.params.key)) {
    throw new AppError('Unknown email trigger', 404, 'NOT_FOUND');
  }
  if (!emailService.isConfigured()) {
    throw new AppError('Email delivery is not configured on the server', 503, 'EMAIL_NOT_CONFIGURED');
  }

  let recipients;
  let settings;
  if (req.params.key === 'missing_certificate') {
    [settings, recipients] = await Promise.all([
      Settings.findOne({ key: 'main' }),
      Coordinator.find({ status: 'active', email: { $type: 'string', $ne: '' } })
        .select('_id email fullName')
        .limit(500)
    ]);
    recipients = await coordinatorsMissingDocuments(settings, recipients);
  } else {
    recipients = await Client.find({
      email: { $type: 'string', $ne: '' },
      callStatus: { $in: ['pending', 'due'] },
      callDueAt: { $lte: new Date(Date.now() + 3 * 86400000) }
    })
      .populate('coordinator', 'fullName')
      .select('name email callDueAt coordinator')
      .limit(500);
  }

  let sentCount = 0;
  let failedCount = 0;
  for (const entry of recipients) {
    const recipient = req.params.key === 'missing_certificate' ? entry.coordinator : entry;
    try {
      if (req.params.key === 'missing_certificate') {
        await emailService.sendCoordinatorReminder(
          recipient.email,
          recipient.fullName,
          {
            missingDocuments: entry.missingDocuments.map((type) => DOCUMENT_LABELS[type] || type),
            triggeredBy: req.user._id
          }
        );
      } else {
        await emailService.sendClientCallReminder(
          recipient.email,
          recipient.name,
          entry.coordinator?.fullName,
          recipient.callDueAt,
          { triggeredBy: req.user._id }
        );
      }
      sentCount += 1;
    } catch (error) {
      if (!['EMAIL_DELIVERY_FAILED', 'EMAIL_NOT_CONFIGURED'].includes(error.code)) throw error;
      failedCount += 1;
    }
  }
  await audit(req, 'EMAIL_TRIGGER_SENT', 'EmailLog', null, {
    trigger: req.params.key,
    count: recipients.length,
    sentCount,
    failedCount
  });
  return success(res, 'Email trigger processed', {
    count: recipients.length,
    sentCount,
    failedCount
  });
});

exports.emailLogs = asyncHandler(async (req, res) => {
  const { page, limit, skip } = pagination(req.query);
  const [items, total] = await Promise.all([
    EmailLog.find({}).sort({ createdAt: -1 }).skip(skip).limit(limit)
      .select('recipientEmail recipientName recipientType template subject status providerMessageId errorCode createdAt'),
    EmailLog.countDocuments({})
  ]);
  return success(res, 'Email delivery logs', { items, page, limit, total });
});

exports.companyCredentials = asyncHandler(async (_req, res) => {
  const items = await CompanyCredential.find({}).select('key label valueMasked coordinatorCanRequest file updatedAt');
  return success(res, 'Company credentials', { items });
});

exports.updateCompanyCredential = asyncHandler(async (req, res) => {
  const { key } = req.params;
  const existing = await CompanyCredential.findOne({ key });
  const value = req.body.value;
  const update = {
    label: req.body.label || existing?.label || key,
    coordinatorCanRequest: key === 'bank' ? false : req.body.coordinatorCanRequest ?? existing?.coordinatorCanRequest ?? true,
    updatedBy: req.user._id
  };
  if (value !== undefined) {
    update.valueEncrypted = encrypt(value);
    update.valueMasked = maskValue(key, value);
  }
  if (req.file) {
    update.file = await storage.saveCloudinary(req.file);
  }
  const credential = await CompanyCredential.findOneAndUpdate(
    { key },
    { $set: update, $setOnInsert: { key } },
    { new: true, upsert: true, runValidators: true }
  );
  if (req.file && existing?.file?.storageKey) {
    await storage.delete(existing.file.storageKey);
  }
  await audit(req, 'COMPANY_CREDENTIAL_UPDATED', 'CompanyCredential', credential._id, { key });
  return success(res, 'Company credential updated', {
    key: credential.key,
    label: credential.label,
    value: credential.valueMasked,
    coordinatorCanRequest: credential.coordinatorCanRequest,
    file: credential.file ? {
      url: credential.file.url,
      originalName: credential.file.originalName,
      mime: credential.file.mime,
      size: credential.file.size
    } : null
  });
});

exports.companyCredentialFile = asyncHandler(async (req, res) => {
  const credential = await CompanyCredential.findOne({ key: req.params.key });
  if (!credential?.file?.storageKey) {
    throw new AppError('Company credential file not found', 404, 'FILE_NOT_FOUND');
  }
  const buffer = await storage.read(credential.file.storageKey);
  const fileName = path.basename(credential.file.originalName).replace(/["\r\n]/g, '');
  res.type(credential.file.mime);
  res.set('Content-Disposition', `attachment; filename="${fileName}"`);
  return res.send(buffer);
});

exports.revealCompanyCredential = asyncHandler(async (req, res) => {
  const credential = await CompanyCredential.findOne({ key: req.params.key });
  if (!credential?.valueEncrypted) throw new AppError('Credential not found', 404, 'NOT_FOUND');
  const value = decrypt(credential.valueEncrypted);
  await audit(req, 'COMPANY_CREDENTIAL_REVEALED', 'CompanyCredential', credential._id, { key: credential.key });
  return success(res, 'Company credential revealed', { key: credential.key, value });
});

exports.directDeals = asyncHandler(async (req, res) => {
  const { page, limit, skip } = pagination(req.query);
  const filter = req.query.search ? { companyName: { $regex: escapeRegex(req.query.search), $options: 'i' } } : {};
  const [items, total] = await Promise.all([
    DirectDeal.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    DirectDeal.countDocuments(filter)
  ]);
  return success(res, 'Direct deals', { items, page, limit, total });
});

exports.createDirectDeal = asyncHandler(async (req, res) => {
  const mobile = req.body.mobile ? normalizePhone(req.body.mobile) : undefined;
  if (req.body.mobile && !mobile) throw new AppError('Invalid mobile number', 400, 'VALIDATION_ERROR');
  const item = await DirectDeal.create({ ...req.body, mobile, createdBy: req.user._id });
  await audit(req, 'DIRECT_DEAL_CREATED', 'DirectDeal', item._id);
  return success(res, 'Direct deal created', { item }, 201);
});

exports.updateDirectDealItem = asyncHandler(async (req, res) => {
  const patch = { ...req.body };
  if (patch.mobile) {
    patch.mobile = normalizePhone(patch.mobile);
    if (!patch.mobile) throw new AppError('Invalid mobile number', 400, 'VALIDATION_ERROR');
  }
  const item = await DirectDeal.findByIdAndUpdate(req.params.id, patch, { new: true, runValidators: true });
  if (!item) throw new AppError('Direct deal not found', 404, 'NOT_FOUND');
  await audit(req, 'DIRECT_DEAL_UPDATED', 'DirectDeal', item._id);
  return success(res, 'Direct deal updated', { item });
});

exports.deleteDirectDeal = asyncHandler(async (req, res) => {
  const item = await DirectDeal.findByIdAndDelete(req.params.id);
  if (!item) throw new AppError('Direct deal not found', 404, 'NOT_FOUND');
  await audit(req, 'DIRECT_DEAL_DELETED', 'DirectDeal', item._id);
  return success(res, 'Direct deal deleted', { id: item._id });
});

exports.getSettings = asyncHandler(async (_req, res) => {
  const settings = await Settings.findOne({ key: 'main' });
  return success(res, 'Settings', { settings });
});

exports.updateSettings = asyncHandler(async (req, res) => {
  const settings = await Settings.findOneAndUpdate(
    { key: 'main' },
    { $set: req.body },
    { new: true, upsert: true, runValidators: true, setDefaultsOnInsert: true }
  );
  await audit(req, 'SETTINGS_UPDATED', 'Settings', settings._id, { fields: Object.keys(req.body) });
  return success(res, 'Settings updated', { settings });
});

exports.health = asyncHandler(async (_req, res) => {
  let uploadUsage = { provider: env.STORAGE_PROVIDER };
  if (env.STORAGE_PROVIDER === 'local') {
    const fs = require('fs/promises');
    const stat = await fs.statfs(pathResolve(env.UPLOAD_DIR));
    uploadUsage = {
      provider: 'local',
      totalBytes: stat.blocks * stat.bsize,
      freeBytes: stat.bfree * stat.bsize
    };
  }
  return success(res, 'Admin health', {
    uptimeSeconds: process.uptime(),
    memory: process.memoryUsage(),
    uploads: uploadUsage,
    nodeVersion: process.version,
    database: mongoose.connection.readyState === 1 ? 'connected' : 'disconnected'
  });
});


async function createReferral({ city, applicant, applicantClient, forMobile, forEmail, targetRole = 'coordinator', issuedBy }) {
  const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
  for (let attempt = 0; attempt < 5; attempt += 1) {
    try {
      return await ReferralCode.create({
        code: referralCode(city),
        applicant,
        applicantClient,
        forMobile,
        forEmail,
        targetRole,
        issuedBy,
        status: 'unused',
        expiresAt
      });
    } catch (error) {
      if (error.code !== 11000 || attempt === 4) throw error;
    }
  }
  throw new AppError('Could not generate referral code', 500);
}

async function revokePreviousReferral(coordinator, exceptReferralId) {
  const filter = { applicant: coordinator._id, status: 'unused' };
  if (exceptReferralId) filter._id = { $ne: exceptReferralId };
  await ReferralCode.updateMany(
    filter,
    { $set: { status: 'revoked' } }
  );
}

function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

function pathResolve(directory) {
  return require('path').resolve(process.cwd(), directory);
}
