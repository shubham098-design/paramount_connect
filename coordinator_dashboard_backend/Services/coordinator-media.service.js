const path = require('path');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const ClientMedia = require('../Models/client-media.model');
const AppError = require('../Utils/AppError');
const storage = require('./storage.service');

const uploadIdPattern = /^[a-f\d]{32}$/i;
const allowedExtensions = new Map([
  ['application/pdf', ['.pdf']],
  ['application/vnd.openxmlformats-officedocument.wordprocessingml.document', ['.docx']],
  ['image/jpeg', ['.jpg', '.jpeg']],
  ['image/png', ['.png']]
]);

function originalFileName(file, submittedName) {
  const name = typeof submittedName === 'string'
    ? submittedName.split(/[\\/]/).pop().trim()
    : '';
  const extension = path.extname(name).toLowerCase();
  const extensions = allowedExtensions.get(file.mimetype);
  if (!name
      || name.length > 120
      || [...name].some((character) => {
        const code = character.charCodeAt(0);
        return code < 32 || code === 127;
      })
      || !extensions?.includes(extension)) {
    throw new AppError('The original file name does not match its file type', 400, 'INVALID_FILE_TYPE');
  }
  return name;
}

async function saveMedia({
  ownerId,
  ownerField,
  ownerName,
  MediaModel,
  uploadId,
  file,
  submittedName
}) {
  if (!file) throw new AppError('A file is required', 400, 'FILE_REQUIRED');
  if (typeof uploadId !== 'string' || !uploadIdPattern.test(uploadId)) {
    throw new AppError('A valid upload ID is required', 400, 'VALIDATION_ERROR');
  }
  file.originalname = originalFileName(file, submittedName);

  const existing = await MediaModel.findOne({ [ownerField]: ownerId, uploadId });
  if (existing) return { media: existing, created: false };

  const saved = await storage.saveCloudinary(file);
  const media = new MediaModel({
    [ownerField]: ownerId,
    uploadId,
    kind: file.mimetype.startsWith('image/') ? 'image' : 'document',
    file: saved
  });

  try {
    await media.save();
    return { media, created: true };
  } catch (error) {
    try {
      await storage.delete(saved.storageKey);
    } catch (cleanupError) {
      console.error(`Could not clean up an unlinked ${ownerName} media file:`, cleanupError.message);
    }

    if (error.code === 11000) {
      const duplicate = await MediaModel.findOne({ [ownerField]: ownerId, uploadId });
      if (duplicate) return { media: duplicate, created: false };
    }
    throw error;
  }
}

function saveCoordinatorMedia({ coordinatorId, ...input }) {
  return saveMedia({
    ...input,
    ownerId: coordinatorId,
    ownerField: 'coordinator',
    ownerName: 'coordinator',
    MediaModel: CoordinatorMedia
  });
}

function saveClientMedia({ clientId, ...input }) {
  return saveMedia({
    ...input,
    ownerId: clientId,
    ownerField: 'client',
    ownerName: 'client',
    MediaModel: ClientMedia
  });
}

module.exports = { saveCoordinatorMedia, saveClientMedia };
