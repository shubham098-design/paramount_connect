const fs = require('fs/promises');
const path = require('path');
const crypto = require('crypto');
const env = require('../Config/env');
const AppError = require('../Utils/AppError');

const cloudinaryKeyPrefix = 'cloudinary:';

function uploadRoot() {
  return path.resolve(process.cwd(), env.UPLOAD_DIR);
}

function validateFileContent(file) {
  const buffer = file.buffer;
  const isPdf = file.mimetype === 'application/pdf'
    && buffer.subarray(0, 5).toString('ascii') === '%PDF-';
  const isDocx = file.mimetype === 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
    && path.extname(file.originalname).toLowerCase() === '.docx'
    && buffer.subarray(0, 4).equals(Buffer.from([0x50, 0x4b, 0x03, 0x04]));
  const isJpeg = file.mimetype === 'image/jpeg'
    && buffer[0] === 0xff && buffer[1] === 0xd8 && buffer[2] === 0xff;
  const isPng = file.mimetype === 'image/png'
    && buffer.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]));
  if (!isPdf && !isDocx && !isJpeg && !isPng) {
    throw new AppError('Uploaded file content does not match its type', 400, 'INVALID_FILE_TYPE');
  }
}

// function getCloudinary() {
//   if (!env.CLOUDINARY_URL) {
//     throw new AppError(
//       'Cloudinary URL missing',
//       503,
//       'STORAGE_NOT_CONFIGURED'
//     );
//   }

//   const cloudinary = require('cloudinary').v2;

//   cloudinary.config({
//     secure: true
//   });

//   return cloudinary;
// }

function getCloudinary() {
  if (!env.CLOUDINARY_URL) {
    throw new AppError(
      'Cloudinary URL missing',
      503,
      'STORAGE_NOT_CONFIGURED'
    );
  }

  const cloudinary = require('cloudinary').v2;

  try {
    const cloudinaryUrl = new URL(env.CLOUDINARY_URL);

    cloudinary.config({
      cloud_name: cloudinaryUrl.hostname,
      api_key: decodeURIComponent(cloudinaryUrl.username),
      api_secret: decodeURIComponent(cloudinaryUrl.password),
      secure: true
    });
  } catch (_error) {
    throw new AppError(
      'Invalid Cloudinary configuration',
      503,
      'STORAGE_NOT_CONFIGURED'
    );
  }

  return cloudinary;
}

function parseCloudinaryKey(storageKey) {
  if (typeof storageKey !== 'string' || !storageKey.startsWith(cloudinaryKeyPrefix)) {
    return null;
  }
  const [, resourceType, format, publicId] = storageKey.split(':', 4);
  const isImage = resourceType === 'image' && ['jpg', 'png'].includes(format);
  const isRawDocument = resourceType === 'raw' && ['pdf', 'docx'].includes(format);
  if ((!isImage && !isRawDocument)
      || !publicId
      || publicId.split('/').some((part) => !part || part === '.' || part === '..')
      || !/^[a-zA-Z0-9._/-]+$/.test(publicId)) {
    throw new AppError('File not found', 404, 'FILE_NOT_FOUND');
  }
  return { resourceType, format, publicId };
}

async function saveToCloudinary(file) {
  const cloudinary = getCloudinary();
  const isImage = file.mimetype === 'image/jpeg' || file.mimetype === 'image/png';
  const resourceType = isImage ? 'image' : 'raw';
  const extension = path.extname(file.originalname).toLowerCase();
  const format = extension === '.jpeg' ? 'jpg' : extension.slice(1);
  const publicId = `pesi/uploads/${crypto.randomUUID()}${isImage ? '' : extension}`;

  const result = await new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream({
      resource_type: resourceType,
      type: 'authenticated',
      public_id: publicId,
      ...(isImage ? { format } : {})
    }, (error, uploaded) => {
      if (error) return reject(error);
      return resolve(uploaded);
    });
    stream.on('error', reject);
    stream.end(file.buffer);
  }).catch((error) => {
    const accessDenied = error?.http_code === 403;
    console.error('Cloudinary upload failed:', {
      name: error?.name,
      httpCode: error?.http_code,
      message: typeof error?.message === 'string'
        ? error.message.slice(0, 300)
        : 'Unknown provider error'
    });
    throw new AppError(
      accessDenied
        ? 'Cloudinary denied the upload. Check that the account is active and its API credentials can upload assets.'
        : 'Could not store the file in Cloudinary',
      502,
      accessDenied ? 'STORAGE_ACCESS_DENIED' : 'STORAGE_PROVIDER_ERROR'
    );
  });
  if (typeof result?.secure_url !== 'string' || !result.secure_url.startsWith('https://')) {
    throw new AppError('Cloudinary did not return a secure file URL', 502, 'STORAGE_PROVIDER_ERROR');
  }

  return {
    storageKey: `${cloudinaryKeyPrefix}${resourceType}:${format}:${result.public_id}`,
    url: result.secure_url,
    originalName: path.basename(file.originalname),
    mime: file.mimetype,
    size: result.bytes ?? file.size
  };
}

async function saveToLocal(file) {
  const extension = path.extname(file.originalname).toLowerCase();
  const storageKey = `${crypto.randomUUID()}${extension}`;
  const root = uploadRoot();
  await fs.mkdir(root, { recursive: true });
  await fs.writeFile(path.join(root, storageKey), file.buffer, { flag: 'wx', mode: 0o600 });
  return {
    storageKey,
    originalName: path.basename(file.originalname),
    mime: file.mimetype,
    size: file.size
  };
}

async function save(file) {
  validateFileContent(file);
  return env.STORAGE_PROVIDER === 'cloudinary'
    ? saveToCloudinary(file)
    : saveToLocal(file);
}

async function saveCloudinary(file) {
  validateFileContent(file);
  return saveToCloudinary(file);
}

async function read(storageKey) {
  const cloudinaryKey = parseCloudinaryKey(storageKey);
  if (cloudinaryKey) {
    const cloudinary = getCloudinary();
    const downloadUrl = cloudinary.utils.private_download_url(
      cloudinaryKey.publicId,
      cloudinaryKey.format,
      {
        resource_type: cloudinaryKey.resourceType,
        type: 'authenticated',
        expires_at: Math.floor(Date.now() / 1000) + 60
      }
    );
    let response;
    try {
      response = await fetch(downloadUrl, { signal: AbortSignal.timeout(15000) });
    } catch (_error) {
      throw new AppError('Could not retrieve the file from Cloudinary', 502, 'STORAGE_PROVIDER_ERROR');
    }
    if (!response.ok) {
      throw new AppError('Could not retrieve the file from Cloudinary', 502, 'STORAGE_PROVIDER_ERROR');
    }
    try {
      return Buffer.from(await response.arrayBuffer());
    } catch (_error) {
      throw new AppError('Could not retrieve the file from Cloudinary', 502, 'STORAGE_PROVIDER_ERROR');
    }
  }

  if (typeof storageKey !== 'string'
      || !storageKey
      || path.basename(storageKey) !== storageKey
      || storageKey === '.'
      || storageKey === '..') {
    throw new AppError('File not found', 404, 'FILE_NOT_FOUND');
  }
  try {
    return await fs.readFile(path.join(uploadRoot(), storageKey));
  } catch (error) {
    if (error.code === 'ENOENT') {
      throw new AppError('File not found', 404, 'FILE_NOT_FOUND');
    }
    throw error;
  }
}

async function remove(storageKey) {
  const cloudinaryKey = parseCloudinaryKey(storageKey);
  if (cloudinaryKey) {
    let result;
    try {
      result = await getCloudinary().uploader.destroy(cloudinaryKey.publicId, {
        resource_type: cloudinaryKey.resourceType,
        type: 'authenticated'
      });
    } catch (_error) {
      throw new AppError('Could not delete the file from Cloudinary', 502, 'STORAGE_PROVIDER_ERROR');
    }
    if (result.result !== 'ok' && result.result !== 'not found') {
      throw new AppError('Could not delete the file from Cloudinary', 502, 'STORAGE_PROVIDER_ERROR');
    }
    return;
  }

  if (typeof storageKey !== 'string'
      || !storageKey
      || path.basename(storageKey) !== storageKey
      || storageKey === '.'
      || storageKey === '..') {
    throw new AppError('File not found', 404, 'FILE_NOT_FOUND');
  }
  await fs.rm(path.join(uploadRoot(), storageKey), { force: true });
}

module.exports = { save, saveCloudinary, read, delete: remove };
