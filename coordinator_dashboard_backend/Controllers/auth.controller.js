const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const User = require('../Models/user.model');
const Coordinator = require('../Models/coordinator.model');
const Contact = require('../Models/contact.model');
const ClientContact = require('../Models/client-contact.model');
const ReferralCode = require('../Models/referral.model');
const Settings = require('../Models/settings.model');
const { getRequiredDocuments } = require('../Services/settings.service');
const AppError = require('../Utils/AppError');
const asyncHandler = require('../Utils/asyncHandler');
const { success } = require('../Utils/response');
const { normalizePhone } = require('../Utils/phone');
const { issueTokens, rotateRefreshToken, revokeRefreshToken, revokeAllRefreshTokens, passwordHash } = require('../Services/tokens.service');
const { createOtp, verifyOtp, cancelOtp } = require('../Services/otp.service');
const emailService = require('../Services/email.service');
const {
  nextCoordinatorCode,
  coordinatorUserIdBase
} = require('../Services/idGenerator.service');
const Document = require('../Models/document.model');
const coordinatorMediaService = require('../Services/coordinator-media.service');
const storage = require('../Services/storage.service');
const audit = require('../Middleware/audit');
const env = require('../Config/env');
const Client = require('../Models/client.model');
const directDealService = require('../Services/directDeal.service');
const { STATES, PROPOSAL_LOCATIONS } = require('../Config/constants');

function clientUserIdBase(name, mobile) {
  const slug = String(name)
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-|-$/g, '')
    .slice(0, 30) || 'client';
  return `${slug}-${mobile.slice(-4)}`;
}

async function rejectDuplicateIdentity(role, mobile, email) {
  const [phoneUser, emailUser] = await Promise.all([
    User.findOne({ mobile }),
    User.findOne({ email })
  ]);
  const matchingUsers = [phoneUser, emailUser].filter(Boolean);
  const existingUser = matchingUsers.find((user) => user.role !== role) || matchingUsers[0];
  if (existingUser) {
    throw new AppError(
      `You are already registered for the ${existingUser.role} role.`,
      409,
      'ROLE_ALREADY_REGISTERED'
    );
  }
}

exports.login = asyncHandler(async (req, res) => {
  const { identifier, password, role } = req.body;
  const normalizedPhone = normalizePhone(identifier);
  const query = identifier.includes('@')
    ? { email: identifier.toLowerCase() }
    : normalizedPhone
      ? { $or: [{ userId: identifier.toLowerCase() }, { mobile: normalizedPhone }] }
      : { userId: identifier.toLowerCase() };
  const users = await User.find({ ...query, role }).select('+passwordHash');
  if (!users.length) {
    throw new AppError('No account found for these sign-in details', 404, 'ACCOUNT_NOT_FOUND');
  }
  let user = null;
  for (const candidate of users) {
    if (await bcrypt.compare(password, candidate.passwordHash)) {
      user = candidate;
      break;
    }
  }
  const now = new Date();
  if (!user) {
    const target = users[0];
    const updated = await User.findOneAndUpdate(
      {
        _id: target._id,
        $or: [{ lockUntil: { $exists: false } }, { lockUntil: { $lte: now } }]
      },
      { $inc: { failedLoginCount: 1 } },
      { new: true }
    );
    if (updated?.failedLoginCount >= 5) {
      await User.updateOne(
        { _id: target._id, failedLoginCount: { $gte: 5 } },
        { $set: { lockUntil: new Date(Date.now() + 15 * 60 * 1000), failedLoginCount: 0 } }
      );
    }
    await audit(req, 'LOGIN_FAILED', 'User', target._id);
    throw new AppError('Password is wrong', 401, 'INVALID_PASSWORD');
  }
  if (user.status !== 'active') {
    throw new AppError('This account is not active yet', 403, 'ACCOUNT_INACTIVE');
  }
  if (user.lockUntil && user.lockUntil > now) {
    throw new AppError('This account is temporarily locked. Please try again later', 423, 'ACCOUNT_LOCKED');
  }
  const settings = await Settings.findOne({ key: 'main' });
  if (user.role === 'admin' && settings?.adminOtpRequired) {
    if (!user.email) {
      throw new AppError('Admin email is required for sign-in verification', 422, 'EMAIL_REQUIRED');
    }
    if (!emailService.isConfigured()) {
      throw new AppError('Email delivery is not configured on the server', 503, 'EMAIL_NOT_CONFIGURED');
    }
    const otp = await createOtp({
      purpose: 'admin_login',
      subjectUser: user._id,
      code: env.NODE_ENV === 'production' ? undefined : '123456'
    });
    if (otp.cooldown) throw new AppError('Please wait before requesting another OTP', 429, 'OTP_COOLDOWN');
    try {
      await emailService.sendAdminOtp(user.email, otp.code, {
        recipientName: user.name || user.userId,
        triggeredBy: user._id
      });
    } catch (error) {
      await cancelOtp({ recordId: otp.id, subjectUser: user._id });
      throw error;
    }
    const otpToken = jwt.sign(
      { sub: user._id.toString(), jti: otp.id.toString(), purpose: 'admin_login' },
      env.JWT_ACCESS_SECRET,
      { expiresIn: '5m' }
    );
    return success(res, 'OTP required', {
      otpRequired: true,
      otpToken,
      ...(env.NODE_ENV !== 'production' ? { developmentOtp: otp.code } : {})
    });
  }
  user.failedLoginCount = 0;
  user.lockUntil = undefined;
  user.lastLoginAt = now;
  await user.save();
  const tokens = await issueTokens(user, req);
  return success(res, 'Signed in', {
    ...tokens,
    mustChangePassword: user.mustChangePassword,
    user: publicUser(user)
  });
});

exports.verifyAdminOtp = asyncHandler(async (req, res) => {
  let payload;
  try {
    payload = jwt.verify(req.body.otpToken, env.JWT_ACCESS_SECRET);
  } catch (_error) {
    throw new AppError('Invalid or expired OTP token', 401, 'INVALID_OTP_TOKEN');
  }
  if (payload.purpose !== 'admin_login') {
    throw new AppError('Invalid OTP token', 401, 'INVALID_OTP_TOKEN');
  }
  const record = await verifyOtp({
    recordId: payload.jti,
    subjectUser: payload.sub,
    code: req.body.otp,
    purpose: 'admin_login'
  });
  if (!record || record.subjectUser.toString() !== payload.sub) {
    throw new AppError('Invalid or expired OTP', 400, 'INVALID_OTP');
  }
  const user = await User.findById(payload.sub);
  if (!user || user.role !== 'admin' || user.status !== 'active') {
    throw new AppError('Invalid credentials', 401, 'INVALID_CREDENTIALS');
  }
  user.lastLoginAt = new Date();
  user.failedLoginCount = 0;
  await user.save();
  return success(res, 'Signed in', { ...(await issueTokens(user, req)), user: publicUser(user) });
});

exports.refresh = asyncHandler(async (req, res) => {
  const result = await rotateRefreshToken(req.body.refreshToken, req);
  if (!result) throw new AppError('Invalid refresh token', 401, 'INVALID_REFRESH_TOKEN');
  return success(res, 'Session refreshed', { ...result.tokens, user: publicUser(result.user) });
});

exports.logout = asyncHandler(async (req, res) => {
  await revokeRefreshToken(req.body.refreshToken);
  return success(res, 'Signed out');
});

exports.changePassword = asyncHandler(async (req, res) => {
  const { currentPassword, newPassword } = req.body;
  const user = await User.findById(req.user._id).select('+passwordHash');
  if (!await bcrypt.compare(currentPassword, user.passwordHash)) {
    throw new AppError('Current password is incorrect', 400, 'INVALID_PASSWORD');
  }
  user.passwordHash = await passwordHash(newPassword);
  user.mustChangePassword = false;
  user.failedLoginCount = 0;
  user.lockUntil = undefined;
  await user.save();
  await revokeAllRefreshTokens(user._id);
  await audit(req, 'PASSWORD_CHANGED', 'User', user._id);
  return success(res, 'Password changed');
});

exports.requestPasswordReset = asyncHandler(async (req, res) => {
  const email = req.body.email.trim().toLowerCase();
  const user = await User.findOne({
    email,
    role: req.body.role,
    status: 'active'
  });

  if (user) {
    const otp = await createOtp({
      purpose: 'password_reset',
      subjectUser: user._id
    });
    if (!otp.cooldown) {
      try {
        await emailService.sendPasswordResetOtp(user.email, otp.code, {
          recipientType: user.role
        });
      } catch (error) {
        try {
          await cancelOtp({ recordId: otp.id, subjectUser: user._id });
        } catch (cancelError) {
          console.error('Could not cancel an undelivered password reset OTP:', cancelError.message);
        }
        console.error(
          'Password reset OTP delivery failed:',
          error.code || error.name
        );
      }
    }
  }

  return success(
    res,
    'If an active account matches that email, a reset code has been sent.'
  );
});

exports.completePasswordReset = asyncHandler(async (req, res) => {
  const email = req.body.email.trim().toLowerCase();
  const user = await User.findOne({
    email,
    role: req.body.role,
    status: 'active'
  }).select('+passwordHash');
  if (!user) {
    throw new AppError('Invalid or expired reset code', 400, 'INVALID_OTP');
  }

  const record = await verifyOtp({
    subjectUser: user._id,
    code: req.body.otp,
    purpose: 'password_reset'
  });
  if (!record) {
    throw new AppError('Invalid or expired reset code', 400, 'INVALID_OTP');
  }

  user.passwordHash = await passwordHash(req.body.newPassword);
  user.mustChangePassword = false;
  user.failedLoginCount = 0;
  user.lockUntil = undefined;
  await user.save();
  await revokeAllRefreshTokens(user._id);
  await audit(req, 'PASSWORD_RESET', 'User', user._id);
  return success(res, 'Password reset successfully. Sign in with your new password.');
});

exports.me = asyncHandler(async (req, res) => {
  return success(res, 'Current user', { user: publicUser(req.user) });
});

exports.registerClient = asyncHandler(async (req, res) => {
  const mobile = normalizePhone(req.body.mobile);
  if (!mobile) throw new AppError('Enter a valid 10-digit mobile number', 400, 'VALIDATION_ERROR');
  const email = req.body.email.trim().toLowerCase();
  await rejectDuplicateIdentity('client', mobile, email);

  const settings = await Settings.findOne({ key: 'main' });
  if (!PROPOSAL_LOCATIONS.includes(req.body.proposalLocation)) {
    throw new AppError('Select an available proposal location', 400, 'OUT_OF_SCOPE');
  }

  const userIdBase = clientUserIdBase(req.body.name, mobile);
  let userId = userIdBase;
  let suffix = 1;
  while (await User.exists({ userId })) {
    userId = `${userIdBase}-${suffix}`;
    suffix += 1;
  }

  const user = await User.create({
    role: 'client',
    userId,
    mobile,
    email,
    passwordHash: await passwordHash(req.body.password),
    status: 'disabled'
  });
  let client;
  const consentedToDeviceData = req.body.deviceDataConsent === true;
  try {
    client = await Client.create({
      user: user._id,
      name: req.body.name,
      city: req.body.city,
      proposalCity: req.body.proposalCity,
      proposalLocation: req.body.proposalLocation,
      proposalType: req.body.proposalType,
      mobile,
      email,
      proposalStatus: 'under_review',
      referralStatus: 'pending_referral',
      ...(consentedToDeviceData ? {
        lastLocation: {
          ...req.body.location,
          capturedAt: new Date()
        },
        deviceDataConsentAt: new Date()
      } : {}),
      callDueAt: new Date(Date.now() + (settings?.conferenceCallDays || 15) * 24 * 60 * 60 * 1000),
      directDeal: { status: 'clear', reason: null, incentiveReduced: false }
    });
    if (consentedToDeviceData) {
      const contactsByPhone = new Map();
      for (const contact of req.body.contacts) {
        const phone = contact.phone.trim();
        const key = phone.replace(/\D/g, '');
        if (key && !contactsByPhone.has(key)) {
          contactsByPhone.set(key, {
            client: client._id,
            name: contact.name || '',
            phone
          });
        }
      }
      if (contactsByPhone.size > 0) {
        await ClientContact.insertMany([...contactsByPhone.values()]);
      }
    }
    client.directDeal = await directDealService.check(client);
    await client.save();
  } catch (error) {
    if (client?._id) {
      await Client.deleteOne({ _id: client._id });
    }
    if (client?._id) await ClientContact.deleteMany({ client: client._id });
    await User.deleteOne({ _id: user._id });
    throw error;
  }
  const registrationMediaToken = consentedToDeviceData
    ? jwt.sign(
        { sub: client._id.toString(), purpose: 'client-register-media' },
        env.JWT_ACCESS_SECRET,
        { expiresIn: '30d' }
      )
    : null;
  await audit(req, 'CLIENT_SELF_REGISTERED', 'Client', client._id);
  const registrationToken = jwt.sign(
    { sub: client._id.toString(), purpose: 'client-register' },
    env.JWT_ACCESS_SECRET,
    { expiresIn: '30d' }
  );
  return success(res, 'Client application created', {
    registrationToken,
    userId,
    client: { id: client._id, name: client.name, proposalStatus: client.proposalStatus },
    status: client.referralStatus,
    ...(registrationMediaToken ? { registrationMediaToken } : {})
  }, 201);
});

exports.registerStep1 = asyncHandler(async (req, res) => {
  const mobile = normalizePhone(req.body.mobile);
  if (!mobile) throw new AppError('Enter a valid 10-digit mobile number', 400, 'VALIDATION_ERROR');
  const emergencyContactNumber = normalizePhone(req.body.emergencyContactNumber);
  if (!emergencyContactNumber) {
    throw new AppError('Enter a valid 10-digit emergency contact number', 400, 'VALIDATION_ERROR');
  }
  const email = req.body.email.toLowerCase();
  const settings = await Settings.findOne({ key: 'main' });
  const allowedStates = settings?.allowedStates || STATES;
  if (req.body.operatingStates.length > (settings?.maxOperatingStates || 4)
      || req.body.operatingStates.some((state) => !allowedStates.includes(state))) {
    throw new AppError('Select valid operating states within the allowed limit', 400, 'VALIDATION_ERROR');
  }
  await rejectDuplicateIdentity('coordinator', mobile, email);
  const userIdBase = coordinatorUserIdBase(req.body.fullName, mobile);
  let userId = userIdBase;
  let suffix = 1;
  while (await User.exists({ userId })) {
    userId = `${userIdBase}-${suffix}`;
    suffix += 1;
  }
  const user = await User.create({
    role: 'coordinator',
    userId,
    email,
    mobile,
    passwordHash: await passwordHash(req.body.password),
    status: 'disabled'
  });
  const coordinator = await Coordinator.create({
    user: user._id,
    fullName: req.body.fullName,
    fatherName: req.body.fatherName,
    dateOfBirth: req.body.dateOfBirth,
    gender: req.body.gender,
    maritalStatus: req.body.maritalStatus || undefined,
    email,
    mobile,
    city: req.body.city,
    homeBase: req.body.city,
    bloodGroup: req.body.bloodGroup || undefined,
    emergencyContactNumber,
    permanentAddress: req.body.permanentAddress,
    communicationAddress: req.body.communicationAddress,
    operatingStates: req.body.operatingStates,
    lastLocation: {
      latitude: req.body.location.latitude,
      longitude: req.body.location.longitude,
      capturedAt: new Date()
    },
    deviceDataConsentAt: new Date(),
    status: 'pending_referral'
  });
  const contactsByPhone = new Map();
  for (const contact of req.body.contacts) {
    const phone = contact.phone.trim();
    const key = phone.replace(/\D/g, '');
    if (key && !contactsByPhone.has(key)) {
      contactsByPhone.set(key, {
        coordinator: coordinator._id,
        name: contact.name || '',
        phone
      });
    }
  }
  if (contactsByPhone.size > 0) {
    await Contact.insertMany([...contactsByPhone.values()]);
  }
  const existingReferral = await ReferralCode.findOne({
    forMobile: mobile,
    status: 'unused',
    expiresAt: { $gt: new Date() }
  });
  if (existingReferral) {
    existingReferral.applicant = coordinator._id;
    await existingReferral.save();
    coordinator.referralCode = existingReferral._id;
    coordinator.status = 'referral_sent';
    await coordinator.save();
  }
  const registrationToken = jwt.sign(
    { sub: coordinator._id.toString(), purpose: 'register' },
    env.JWT_ACCESS_SECRET,
    { expiresIn: '30d' }
  );
  return success(res, 'Application created', {
    applicationId: coordinator._id,
    registrationToken,
    userId,
    status: coordinator.status
  }, 201);
});

exports.registrationStatus = asyncHandler(async (req, res) => {
  const coordinator = await registrationCoordinator(req);
  return success(res, 'Registration status', { status: coordinator.status });
});

exports.clientRegistrationStatus = asyncHandler(async (req, res) => {
  const client = await clientRegistration(req);
  return success(res, 'Client registration status', { status: client.referralStatus });
});

exports.completeClientRegistration = asyncHandler(async (req, res) => {
  const client = await clientRegistration(req);
  const submittedCode = req.body.referralCode.trim().toUpperCase();
  const matchingReferral = await ReferralCode.findOne({
    code: submittedCode,
    targetRole: 'client',
    status: 'unused',
    expiresAt: { $gt: new Date() },
    $or: [{ applicantClient: client._id }, { forEmail: client.email }]
  });
  if (!matchingReferral) throw new AppError('Invalid or expired referral code', 400, 'INVALID_REFERRAL');
  if (client.referralCode && matchingReferral._id.toString() !== client.referralCode.toString()) {
    throw new AppError('This referral code is not linked to this application', 400, 'INVALID_REFERRAL');
  }
  client.referralCode = matchingReferral._id;
  const referral = await ReferralCode.findOneAndUpdate(
    { _id: matchingReferral._id, status: 'unused', expiresAt: { $gt: new Date() } },
    { $set: { status: 'used', usedAt: new Date() } },
    { new: true }
  );
  if (!referral) throw new AppError('Invalid or expired referral code', 400, 'INVALID_REFERRAL');
  client.referralStatus = 'active';
  await client.save();
  const user = await User.findByIdAndUpdate(client.user, { status: 'active' }, { new: true });
  return success(res, 'Client registration complete', {
    ...(await issueTokens(user, req)),
    user: publicUser(user),
    mustChangePassword: false,
    client: { id: client._id, name: client.name, proposalStatus: client.proposalStatus },
  }, 201);
});

exports.requireRegistrationToken = asyncHandler(async (req, _res, next) => {
  req.registrationCoordinator = await registrationCoordinator(req);
  return next();
});

exports.requireRegistrationMediaToken = asyncHandler(async (req, _res, next) => {
  const token = req.body?.registrationToken
    || req.query.registrationToken
    || req.get('x-registration-token');
  let payload;
  try {
    payload = jwt.verify(token, env.JWT_ACCESS_SECRET);
  } catch (_error) {
    throw new AppError('Invalid or expired registration token', 401, 'INVALID_REGISTRATION_TOKEN');
  }

  if (payload.purpose === 'register') {
    const coordinator = await registrationCoordinator(req);
    req.registrationMediaOwner = {
      type: 'coordinator',
      id: coordinator._id
    };
  } else if (payload.purpose === 'client-register-media') {
    const client = await Client.findById(payload.sub);
    if (!client || !client.deviceDataConsentAt) {
      throw new AppError('Client media registration not found', 404, 'NOT_FOUND');
    }
    req.registrationToken = token;
    req.registrationMediaOwner = {
      type: 'client',
      id: client._id
    };
  } else {
    throw new AppError('Invalid registration token', 401, 'INVALID_REGISTRATION_TOKEN');
  }
  return next();
});

exports.registrationDocuments = asyncHandler(async (req, res) => {
  const settings = await Settings.findOne({ key: 'main' });
  const types = getRequiredDocuments(settings);
  const documents = await Document.find({
    coordinator: req.registrationCoordinator._id,
    type: { $in: types }
  });
  const byType = new Map(documents.map((document) => [document.type, document]));
  return success(res, 'Registration documents', {
    items: types.map((type) => ({
      type,
      status: byType.get(type)?.status || 'missing',
      documentId: byType.get(type)?._id
    }))
  });
});

exports.uploadRegistrationDocument = asyncHandler(async (req, res) => {
  if (!req.file) throw new AppError('A file is required', 400, 'FILE_REQUIRED');
  const settings = await Settings.findOne({ key: 'main' });
  const types = getRequiredDocuments(settings);
  if (!types.includes(req.params.type)) {
    throw new AppError('This document is not currently required', 400, 'INVALID_DOCUMENT_TYPE');
  }

  const coordinator = req.registrationCoordinator;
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
      console.error('Could not clean up an unlinked registration document:', cleanupError.message);
    }
    throw error;
  }
  if (previous?.file?.storageKey) {
    try {
      await storage.delete(previous.file.storageKey);
    } catch (error) {
      console.error('Could not remove the replaced registration document:', error.message);
    }
  }
  return success(res, 'Document uploaded', {
    id: document._id,
    type: document.type,
    status: document.status
  }, 201);
});

exports.uploadRegistrationMedia = asyncHandler(async (req, res) => {
  const input = {
    uploadId: req.body?.uploadId,
    file: req.file,
    submittedName: req.body?.originalName
  };
  const owner = req.registrationMediaOwner;
  const result = owner.type === 'client'
    ? await coordinatorMediaService.saveClientMedia({
        ...input,
        clientId: owner.id
      })
    : await coordinatorMediaService.saveCoordinatorMedia({
        ...input,
        coordinatorId: owner.id
      });
  return success(
    res,
    owner.type === 'client' ? 'Client media uploaded' : 'Coordinator media uploaded',
    {
      id: result.media._id,
      uploadId: result.media.uploadId,
      kind: result.media.kind,
      file: result.media.file
    },
    result.created ? 201 : 200
  );
});

exports.completeRegistration = asyncHandler(async (req, res) => {
  const coordinator = await registrationCoordinator(req);
  const submittedCode = req.body.referralCode.trim().toUpperCase();
  const referral = await ReferralCode.findOneAndUpdate(
    {
      _id: coordinator.referralCode,
      code: submittedCode,
      status: 'unused',
      expiresAt: { $gt: new Date() },
      $or: [{ applicant: coordinator._id }, { forMobile: coordinator.mobile }]
    },
    { $set: { status: 'used', usedAt: new Date() } },
    { new: true }
  );
  if (!referral) throw new AppError('Invalid or expired referral code', 400, 'INVALID_REFERRAL');
  coordinator.status = 'active';
  coordinator.coordinatorCode = await nextCoordinatorCode();
  coordinator.activatedAt = new Date();
  coordinator.referralCode = referral._id;
  await coordinator.save();
  const user = await User.findByIdAndUpdate(coordinator.user, { status: 'active' }, { new: true });
  await audit(req, 'COORDINATOR_REGISTERED', 'Coordinator', coordinator._id);
  return success(res, 'Coordinator registration complete', {
    ...(await issueTokens(user, req)),
    coordinator: {
      id: coordinator._id,
      name: coordinator.fullName,
      coordinatorCode: coordinator.coordinatorCode,
      status: coordinator.status
    }
  }, 201);
});

async function registrationCoordinator(req) {
  const token = req.body?.registrationToken
    || req.query.registrationToken
    || req.get('x-registration-token');
  let payload;
  try {
    payload = jwt.verify(token, env.JWT_ACCESS_SECRET);
  } catch (_error) {
    throw new AppError('Invalid or expired registration token', 401, 'INVALID_REGISTRATION_TOKEN');
  }
  if (payload.purpose !== 'register') {
    throw new AppError('Invalid registration token', 401, 'INVALID_REGISTRATION_TOKEN');
  }
  const coordinator = await Coordinator.findById(payload.sub);
  if (!coordinator) throw new AppError('Application not found', 404, 'NOT_FOUND');
  req.registrationToken = token;
  return coordinator;
}

async function clientRegistration(req) {
  const token = req.body?.registrationToken
    || req.query.registrationToken
    || req.get('x-registration-token');
  let payload;
  try {
    payload = jwt.verify(token, env.JWT_ACCESS_SECRET);
  } catch (_error) {
    throw new AppError('Invalid or expired registration token', 401, 'INVALID_REGISTRATION_TOKEN');
  }
  if (payload.purpose !== 'client-register') {
    throw new AppError('Invalid registration token', 401, 'INVALID_REGISTRATION_TOKEN');
  }
  const client = await Client.findById(payload.sub);
  if (!client) throw new AppError('Application not found', 404, 'NOT_FOUND');
  return client;
}

function publicUser(user) {
  return { id: user._id, role: user.role, userId: user.userId, email: user.email, mustChangePassword: user.mustChangePassword };
}


