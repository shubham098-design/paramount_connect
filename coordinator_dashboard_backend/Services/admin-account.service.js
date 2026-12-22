const User = require('../Models/user.model');
const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const ClientContact = require('../Models/client-contact.model');
const Contact = require('../Models/contact.model');
const Document = require('../Models/document.model');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const ClientMedia = require('../Models/client-media.model');
const ShareRequest = require('../Models/share-request.model');
const ReferralCode = require('../Models/referral.model');
const RefreshToken = require('../Models/refresh-token.model');
const OtpToken = require('../Models/otp-token.model');
const storage = require('./storage.service');
const AppError = require('../Utils/AppError');

async function removeStoredFiles(storageKeys, accountType) {
  const warnings = [];
  for (const storageKey of new Set(storageKeys.filter(Boolean))) {
    try {
      await storage.delete(storageKey);
    } catch (error) {
      console.error(`Could not remove a deleted ${accountType} file`, error.message);
      warnings.push('Some uploaded files could not be removed from storage.');
    }
  }
  return [...new Set(warnings)];
}

async function removeUser(userId, role) {
  if (!userId) return;
  await RefreshToken.deleteMany({ user: userId });
  await OtpToken.deleteMany({ subjectUser: userId });
  await User.deleteOne({ _id: userId, role });
}

async function deleteCoordinatorAccount(id) {
  const coordinator = await Coordinator.findById(id);
  if (!coordinator) throw new AppError('Coordinator not found', 404, 'NOT_FOUND');

  const [documents, media] = await Promise.all([
    Document.find({ coordinator: coordinator._id }).select('file.storageKey'),
    CoordinatorMedia.find({ coordinator: coordinator._id }).select('file.storageKey')
  ]);
  const storageKeys = [
    coordinator.profilePhoto?.storageKey,
    ...documents.map((document) => document.file?.storageKey),
    ...media.map((item) => item.file?.storageKey)
  ];

  if (coordinator.user) {
    await User.updateOne(
      { _id: coordinator.user, role: 'coordinator' },
      { $set: { status: 'disabled' } }
    );
    await RefreshToken.updateMany(
      { user: coordinator.user, revokedAt: { $exists: false } },
      { $set: { revokedAt: new Date() } }
    );
  }

  await Client.updateMany(
    { coordinator: coordinator._id },
    { $unset: { coordinator: 1 } }
  );
  await Promise.all([
    Contact.deleteMany({ coordinator: coordinator._id }),
    Document.deleteMany({ coordinator: coordinator._id }),
    CoordinatorMedia.deleteMany({ coordinator: coordinator._id }),
    ShareRequest.deleteMany({ coordinator: coordinator._id }),
    ReferralCode.deleteMany({
      $or: [
        { applicant: coordinator._id },
        ...(coordinator.referralCode ? [{ _id: coordinator.referralCode }] : [])
      ]
    })
  ]);
  await removeUser(coordinator.user, 'coordinator');
  await Coordinator.deleteOne({ _id: coordinator._id });

  return {
    id: coordinator._id,
    name: coordinator.fullName,
    storageCleanupWarnings: await removeStoredFiles(storageKeys, 'coordinator')
  };
}

async function deleteClientAccount(id) {
  const client = await Client.findById(id);
  if (!client) throw new AppError('Client not found', 404, 'NOT_FOUND');

  const media = await ClientMedia.find({ client: client._id }).select('file.storageKey');
  const storageKeys = [
    client.profilePhoto?.storageKey,
    ...media.map((item) => item.file?.storageKey)
  ];

  if (client.user) {
    await User.updateOne(
      { _id: client.user, role: 'client' },
      { $set: { status: 'disabled' } }
    );
    await RefreshToken.updateMany(
      { user: client.user, revokedAt: { $exists: false } },
      { $set: { revokedAt: new Date() } }
    );
  }

  await Promise.all([
    ClientContact.deleteMany({ client: client._id }),
    ClientMedia.deleteMany({ client: client._id }),
    ShareRequest.deleteMany({ client: client._id }),
    ReferralCode.deleteMany({
      $or: [
        { applicantClient: client._id },
        ...(client.referralCode ? [{ _id: client.referralCode }] : [])
      ]
    })
  ]);
  await removeUser(client.user, 'client');
  await Client.deleteOne({ _id: client._id });

  return {
    id: client._id,
    name: client.name,
    storageCleanupWarnings: await removeStoredFiles(storageKeys, 'client')
  };
}

module.exports = { deleteCoordinatorAccount, deleteClientAccount };
