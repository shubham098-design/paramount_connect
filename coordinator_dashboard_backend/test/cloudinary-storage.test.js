process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';
process.env.STORAGE_PROVIDER = 'cloudinary';
process.env.CLOUDINARY_URL = 'cloudinary://test-key:test-secret@example-cloud';

const test = require('node:test');
const assert = require('node:assert/strict');
const cloudinary = require('cloudinary').v2;
const storage = require('../Services/storage.service');

test('Cloudinary storage uploads private assets and reads/deletes by resource key', async (t) => {
  const originalUploadStream = cloudinary.uploader.upload_stream;
  const originalDestroy = cloudinary.uploader.destroy;
  const originalPrivateDownloadUrl = cloudinary.utils.private_download_url;
  const originalFetch = global.fetch;
  let uploadedOptions;
  let destroyedOptions;
  let downloadArguments;
  const content = Buffer.from('%PDF-1.7 private document');

  cloudinary.uploader.upload_stream = (options, callback) => ({
    on() {
      return this;
    },
    end(buffer) {
      uploadedOptions = options;
      callback(null, {
        public_id: options.public_id,
        secure_url: 'https://res.cloudinary.test/certificate.pdf',
        bytes: buffer.length
      });
    }
  });
  cloudinary.uploader.destroy = async (_publicId, options) => {
    destroyedOptions = options;
    return { result: 'ok' };
  };
  cloudinary.utils.private_download_url = (...args) => {
    downloadArguments = args;
    return 'https://cloudinary.invalid/private-download';
  };
  global.fetch = async () => ({
    ok: true,
    arrayBuffer: async () => content
  });
  t.after(() => {
    cloudinary.uploader.upload_stream = originalUploadStream;
    cloudinary.uploader.destroy = originalDestroy;
    cloudinary.utils.private_download_url = originalPrivateDownloadUrl;
    global.fetch = originalFetch;
  });

  const saved = await storage.save({
    buffer: content,
    originalname: 'certificate.pdf',
    mimetype: 'application/pdf',
    size: content.length
  });

  assert.equal(uploadedOptions.resource_type, 'raw');
  assert.equal(uploadedOptions.type, 'authenticated');
  assert.match(saved.storageKey, /^cloudinary:raw:pdf:pesi\/uploads\/.+\.pdf$/);
  assert.equal(saved.url, 'https://res.cloudinary.test/certificate.pdf');
  assert.deepEqual(await storage.read(saved.storageKey), content);
  assert.equal(downloadArguments[1], 'pdf');
  assert.equal(downloadArguments[2].resource_type, 'raw');
  assert.equal(downloadArguments[2].type, 'authenticated');

  await storage.delete(saved.storageKey);
  assert.deepEqual(destroyedOptions, {
    resource_type: 'raw',
    type: 'authenticated'
  });
});

test('Cloudinary storage accepts DOCX files and persists a secure URL', async (t) => {
  const originalUploadStream = cloudinary.uploader.upload_stream;
  let uploadedOptions;
  cloudinary.uploader.upload_stream = (options, callback) => ({
    on() {
      return this;
    },
    end(buffer) {
      uploadedOptions = options;
      callback(null, {
        public_id: options.public_id,
        secure_url: 'https://res.cloudinary.test/company.docx',
        bytes: buffer.length
      });
    }
  });
  t.after(() => {
    cloudinary.uploader.upload_stream = originalUploadStream;
  });

  const content = Buffer.from([0x50, 0x4b, 0x03, 0x04, 0x00]);
  const saved = await storage.saveCloudinary({
    buffer: content,
    originalname: 'company.docx',
    mimetype: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    size: content.length
  });

  assert.equal(uploadedOptions.resource_type, 'raw');
  assert.equal(uploadedOptions.type, 'authenticated');
  assert.match(saved.storageKey, /^cloudinary:raw:docx:pesi\/uploads\/.+\.docx$/);
  assert.equal(saved.url, 'https://res.cloudinary.test/company.docx');
  assert.equal(saved.mime, 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
});

test('Cloudinary storage normalizes JPEG extensions for authenticated image keys', async (t) => {
  const originalUploadStream = cloudinary.uploader.upload_stream;
  let uploadedOptions;
  cloudinary.uploader.upload_stream = (options, callback) => ({
    on() {
      return this;
    },
    end(buffer) {
      uploadedOptions = options;
      callback(null, {
        public_id: options.public_id,
        secure_url: 'https://res.cloudinary.test/profile.jpg',
        bytes: buffer.length
      });
    }
  });
  t.after(() => {
    cloudinary.uploader.upload_stream = originalUploadStream;
  });

  const content = Buffer.from([0xff, 0xd8, 0xff, 0x00]);
  const saved = await storage.saveCloudinary({
    buffer: content,
    originalname: 'profile.jpeg',
    mimetype: 'image/jpeg',
    size: content.length
  });

  assert.equal(uploadedOptions.resource_type, 'image');
  assert.equal(uploadedOptions.format, 'jpg');
  assert.match(saved.storageKey, /^cloudinary:image:jpg:pesi\/uploads\/.+$/);
  assert.equal(saved.url, 'https://res.cloudinary.test/profile.jpg');
});

test('Cloudinary 403 errors are reported as access denied', async (t) => {
  const originalUploadStream = cloudinary.uploader.upload_stream;
  cloudinary.uploader.upload_stream = (_options, callback) => ({
    on() {
      return this;
    },
    end() {
      callback({ name: 'UnexpectedResponse', http_code: 403 });
    }
  });
  t.after(() => {
    cloudinary.uploader.upload_stream = originalUploadStream;
  });

  await assert.rejects(
    storage.saveCloudinary({
      buffer: Buffer.from([0xff, 0xd8, 0xff]),
      originalname: 'profile.jpg',
      mimetype: 'image/jpeg',
      size: 3
    }),
    (error) => error.code === 'STORAGE_ACCESS_DENIED'
  );
});
