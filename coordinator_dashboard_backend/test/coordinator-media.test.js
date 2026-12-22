process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/coordinator-media-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const {
  globalLimiter,
  registrationMediaLimiter
} = require('../Middleware/rateLimiters');
const CoordinatorMedia = require('../Models/coordinator-media.model');
const ClientMedia = require('../Models/client-media.model');
const storage = require('../Services/storage.service');
const {
  saveCoordinatorMedia,
  saveClientMedia
} = require('../Services/coordinator-media.service');

test('allows bulk registration media requests past the global API limit', async (t) => {
  const app = express();
  app.post(
    '/api/auth/register/media',
    globalLimiter,
    registrationMediaLimiter,
    (_req, res) => res.sendStatus(204)
  );
  const server = require('node:http').createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve, reject) => {
    server.close((error) => error ? reject(error) : resolve());
  }));
  const url = `http://127.0.0.1:${server.address().port}/api/auth/register/media`;

  for (let index = 0; index < 101; index++) {
    const response = await fetch(url, { method: 'POST' });
    assert.equal(response.status, 204);
  }
});

test('stores Cloudinary URLs and makes upload retries idempotent', async (t) => {
  const originals = {
    findOne: CoordinatorMedia.findOne,
    save: CoordinatorMedia.prototype.save,
    saveCloudinary: storage.saveCloudinary,
    delete: storage.delete
  };
  const savedRecords = [];
  let cloudinaryUploads = 0;
  t.after(() => {
    CoordinatorMedia.findOne = originals.findOne;
    CoordinatorMedia.prototype.save = originals.save;
    storage.saveCloudinary = originals.saveCloudinary;
    storage.delete = originals.delete;
  });

  CoordinatorMedia.findOne = async ({ uploadId }) =>
    savedRecords.find((record) => record.uploadId === uploadId) || null;
  CoordinatorMedia.prototype.save = async function save() {
    savedRecords.push(this);
  };
  storage.saveCloudinary = async (file) => {
    cloudinaryUploads += 1;
    return {
      storageKey: 'cloudinary:image:jpg:pesi/uploads/profile',
      url: 'https://res.cloudinary.test/profile.jpg',
      originalName: file.originalname,
      mime: file.mimetype,
      size: file.size
    };
  };
  storage.delete = async () => {};

  const input = {
    coordinatorId: 'aaaaaaaaaaaaaaaaaaaaaaaa',
    uploadId: 'b'.repeat(32),
    file: {
      originalname: 'b'.repeat(32) + '.jpg',
      mimetype: 'image/jpeg',
      size: 12,
      buffer: Buffer.from([0xff, 0xd8, 0xff])
    },
    submittedName: 'profile.jpeg'
  };

  const first = await saveCoordinatorMedia(input);
  const retry = await saveCoordinatorMedia(input);

  assert.equal(first.created, true);
  assert.equal(first.media.kind, 'image');
  assert.equal(first.media.file.url, 'https://res.cloudinary.test/profile.jpg');
  assert.equal(first.media.file.originalName, 'profile.jpeg');
  assert.equal(retry.created, false);
  assert.equal(retry.media.uploadId, input.uploadId);
  assert.equal(cloudinaryUploads, 1);
});

test('rejects a submitted filename whose extension conflicts with its MIME type', async () => {
  await assert.rejects(
    saveCoordinatorMedia({
      coordinatorId: 'aaaaaaaaaaaaaaaaaaaaaaaa',
      uploadId: 'c'.repeat(32),
      file: {
        originalname: 'upload.jpg',
        mimetype: 'image/jpeg',
        size: 12,
        buffer: Buffer.from([0xff, 0xd8, 0xff])
      },
      submittedName: 'report.pdf'
    }),
    (error) => error.code === 'INVALID_FILE_TYPE'
  );
});

test('stores independent client media in Cloudinary and links it to the client', async (t) => {
  const originals = {
    findOne: ClientMedia.findOne,
    save: ClientMedia.prototype.save,
    saveCloudinary: storage.saveCloudinary,
    delete: storage.delete
  };
  let savedRecord;
  t.after(() => {
    ClientMedia.findOne = originals.findOne;
    ClientMedia.prototype.save = originals.save;
    storage.saveCloudinary = originals.saveCloudinary;
    storage.delete = originals.delete;
  });

  ClientMedia.findOne = async () => null;
  ClientMedia.prototype.save = async function save() {
    savedRecord = this;
  };
  storage.saveCloudinary = async (file) => ({
    storageKey: 'cloudinary:image:jpg:pesi/client-media/photo',
    url: 'https://res.cloudinary.test/client-photo.jpg',
    originalName: file.originalname,
    mime: file.mimetype,
    size: file.size
  });
  storage.delete = async () => {};

  const result = await saveClientMedia({
    clientId: 'cccccccccccccccccccccccc',
    uploadId: 'd'.repeat(32),
    file: {
      originalname: 'd'.repeat(32) + '.jpg',
      mimetype: 'image/jpeg',
      size: 12,
      buffer: Buffer.from([0xff, 0xd8, 0xff])
    },
    submittedName: 'client-photo.jpg'
  });

  assert.equal(result.created, true);
  assert.equal(result.media.kind, 'image');
  assert.equal(result.media.file.url, 'https://res.cloudinary.test/client-photo.jpg');
  assert.equal(savedRecord.client.toString(), 'cccccccccccccccccccccccc');
});
