process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/coordinator-profile-photo-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Coordinator = require('../Models/coordinator.model');
const controller = require('../Controllers/coordinator.controller');
const storage = require('../Services/storage.service');

test('serves the saved coordinator profile photo as an authenticated image', async (t) => {
  const originals = {
    findOne: Coordinator.findOne,
    read: storage.read
  };
  const photoBytes = Buffer.from('profile photo');
  t.after(() => {
    Coordinator.findOne = originals.findOne;
    storage.read = originals.read;
  });

  Coordinator.findOne = () => ({
    populate: async () => ({
      _id: 'aaaaaaaaaaaaaaaaaaaaaaaa',
      profilePhoto: {
        storageKey: 'profile-photo.jpg',
        originalName: 'profile-photo.jpg',
        mime: 'image/jpeg'
      }
    })
  });
  storage.read = async (storageKey) => {
    assert.equal(storageKey, 'profile-photo.jpg');
    return photoBytes;
  };

  const response = {
    headers: {},
    type(value) {
      this.contentType = value;
      return this;
    },
    set(name, value) {
      this.headers[name] = value;
      return this;
    },
    send(body) {
      this.body = body;
      return this;
    }
  };

  await new Promise((resolve, reject) => {
    response.send = function send(body) {
      this.body = body;
      resolve();
      return this;
    };
    controller.profilePhotoFile(
      { user: { _id: 'bbbbbbbbbbbbbbbbbbbbbbbb' } },
      response,
      reject
    );
  });

  assert.equal(response.contentType, 'image/jpeg');
  assert.equal(response.headers['Content-Disposition'], 'inline; filename="profile-photo.jpg"');
  assert.deepEqual(response.body, photoBytes);
});
