process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';
process.env.STORAGE_PROVIDER = 'local';
process.env.UPLOAD_DIR = require('path').join(
  require('os').tmpdir(),
  `pesi-storage-test-${process.pid}-${require('crypto').randomUUID()}`
);

const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const storage = require('../Services/storage.service');

test('local storage saves, reads and deletes a validated file', async (t) => {
  const file = {
    buffer: Buffer.from('%PDF-1.7 test file'),
    originalname: 'application.pdf',
    mimetype: 'application/pdf',
    size: 18
  };
  const saved = await storage.save(file);
  t.after(() => fs.rm(process.env.UPLOAD_DIR, { recursive: true, force: true }));

  assert.equal(saved.originalName, file.originalname);
  assert.equal(saved.mime, file.mimetype);
  assert.deepEqual(await storage.read(saved.storageKey), file.buffer);

  await storage.delete(saved.storageKey);
  await assert.rejects(
    storage.read(saved.storageKey),
    (error) => error.code === 'FILE_NOT_FOUND'
  );
});

test('storage rejects file content that does not match its MIME type', async () => {
  await assert.rejects(
    storage.save({
      buffer: Buffer.from('not a PDF'),
      originalname: 'application.pdf',
      mimetype: 'application/pdf',
      size: 10
    }),
    (error) => error.code === 'INVALID_FILE_TYPE'
  );
});
