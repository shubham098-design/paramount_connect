const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const User = require('../Models/user.model');
const Settings = require('../Models/settings.model');
const AppError = require('../Utils/AppError');
const asyncHandler = require('../Utils/asyncHandler');
const { success } = require('../Utils/response');
const pagination = require('../Utils/pagination');
const { normalizePhone } = require('../Utils/phone');
const directDealService = require('../Services/directDeal.service');
const audit = require('../Middleware/audit');
const { PROPOSAL_LOCATIONS } = require('../Config/constants');

async function coordinatorForUser(userId) {
  const coordinator = await Coordinator.findOne({ user: userId, status: 'active' });
  if (!coordinator) throw new AppError('Coordinator profile not found', 404, 'NOT_FOUND');
  return coordinator;
}

exports.create = asyncHandler(async (req, res) => {
  const coordinator = await coordinatorForUser(req.user._id);
  const settings = await Settings.findOne({ key: 'main' });
  if (!PROPOSAL_LOCATIONS.includes(req.body.proposalLocation)) {
    throw new AppError('Select an available proposal location', 400, 'OUT_OF_SCOPE');
  }
  const mobile = normalizePhone(req.body.mobile);
  if (!mobile) throw new AppError('Enter a valid mobile number', 400, 'VALIDATION_ERROR');
  const email = req.body.email.trim().toLowerCase();
  const client = await Client.create({
    coordinator: coordinator._id,
    name: req.body.name,
    city: req.body.city,
    proposalCity: req.body.proposalCity,
    proposalLocation: req.body.proposalLocation,
    proposalType: req.body.proposalType,
    gender: req.body.gender || [],
    mobile,
    email,
    contactPrivacy: req.body.contactPrivacy ?? true,
    referralStatus: 'active',
    callDueAt: new Date(Date.now() + (settings?.conferenceCallDays || 15) * 24 * 60 * 60 * 1000),
    directDeal: { status: 'clear', reason: null, incentiveReduced: false }
  });
  client.directDeal = await directDealService.check(client);
  await client.save();
  await audit(req, 'CLIENT_CREATED', 'Client', client._id);
  return success(res, 'Client registered', {
    client: safeClient(client)
  }, 201);
});

exports.list = asyncHandler(async (req, res) => {
  const coordinator = await coordinatorForUser(req.user._id);
  const { page, limit, skip } = pagination(req.query);
  const filter = { coordinator: coordinator._id };
  if (req.query.search) filter.name = { $regex: escapeRegex(req.query.search), $options: 'i' };
  if (req.query.call) filter.callStatus = req.query.call;
  const [items, total] = await Promise.all([
    Client.find(filter).populate('user', 'mobile email').sort({ createdAt: -1 }).skip(skip).limit(limit),
    Client.countDocuments(filter)
  ]);
  return success(res, 'Clients', { items: items.map(safeClient), page, limit, total });
});

exports.get = asyncHandler(async (req, res) => {
  const coordinator = await coordinatorForUser(req.user._id);
  const client = await Client.findOne({ _id: req.params.id, coordinator: coordinator._id })
    .populate('user', 'mobile email');
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  return success(res, 'Client', { client: safeClient(client) });
});

exports.update = asyncHandler(async (req, res) => {
  const coordinator = await coordinatorForUser(req.user._id);
  const client = await Client.findOne({ _id: req.params.id, coordinator: coordinator._id });
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');
  const patch = req.body;
  if (patch.proposalLocation && !PROPOSAL_LOCATIONS.includes(patch.proposalLocation)) {
    throw new AppError('Select an available proposal location', 400, 'OUT_OF_SCOPE');
  }
  if (patch.mobile) {
    patch.mobile = normalizePhone(patch.mobile);
    if (!patch.mobile) throw new AppError('Enter a valid mobile number', 400, 'VALIDATION_ERROR');
  }
  if (patch.email) patch.email = patch.email.trim().toLowerCase();

  const user = client.user ? await User.findById(client.user) : null;
  if (client.user && !user) throw new AppError('Client account not found', 404, 'NOT_FOUND');

  if (user && patch.mobile !== undefined) user.mobile = patch.mobile;
  if (user && patch.email !== undefined) user.email = patch.email;
  Object.assign(client, patch);
  client.directDeal = await directDealService.check(client);
  if (user) await user.save();
  await client.save();
  await client.populate('user', 'mobile email');
  await audit(req, 'CLIENT_UPDATED', 'Client', client._id, { fields: Object.keys(patch) });
  return success(res, 'Client updated', { client: safeClient(client) });
});

function safeClient(client) {
  const value = client.toObject();
  const user = client.user;
  if (!value.mobile && typeof user?.mobile === 'string') value.mobile = user.mobile;
  if (!value.email && typeof user?.email === 'string') value.email = user.email;
  if (user?._id) value.user = user._id;
  return value;
}

function escapeRegex(value) {
  return String(value).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
