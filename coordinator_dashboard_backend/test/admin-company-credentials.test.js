process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/admin-company-credentials-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const CompanyCredential = require('../Models/company-credential.model');
const AuditLog = require('../Models/audit.model');
const storage = require('../Services/storage.service');
const controller = require('../Controllers/admin.controller');

test('admin company credential upload stores Cloudinary URL and private storage key', async (t) => {
  const originals = {
    findOne: CompanyCredential.findOne,
    findOneAndUpdate: CompanyCredential.findOneAndUpdate,
    auditCreate: AuditLog.create,
    saveCloudinary: storage.saveCloudinary
  };
  t.after(() => {
    CompanyCredential.findOne = originals.findOne;
    CompanyCredential.findOneAndUpdate = originals.findOneAndUpdate;
    AuditLog.create = originals.auditCreate;
    storage.saveCloudinary = originals.saveCloudinary;
  });

  const cloudinaryFile = {
    storageKey: 'cloudinary:raw:pdf:pesi/uploads/company-gst.pdf',
    url: 'https://res.cloudinary.test/company-gst.pdf',
    originalName: 'company-gst.pdf',
    mime: 'application/pdf',
    size: 128
  };
  let savedUpdate;
  CompanyCredential.findOne = async () => null;
  CompanyCredential.findOneAndUpdate = async (_filter, update) => {
    savedUpdate = update;
    return {
      _id: 'credential-id',
      key: 'gst',
      label: 'GST certificate',
      valueMasked: '',
      coordinatorCanRequest: true,
      file: update.$set.file
    };
  };
  AuditLog.create = async () => ({});
  storage.saveCloudinary = async () => cloudinaryFile;

  const response = await new Promise((resolve, reject) => {
    controller.updateCompanyCredential(
      {
        params: { key: 'gst' },
        body: { label: 'GST certificate' },
        file: { originalname: 'company-gst.pdf' },
        user: { _id: 'admin-id' }
      },
      {
        status() {
          return this;
        },
        json(body) {
          resolve(body);
        }
      },
      reject
    );
  });

  assert.deepEqual(savedUpdate.$set.file, cloudinaryFile);
  assert.deepEqual(response.data.file, {
    url: cloudinaryFile.url,
    originalName: cloudinaryFile.originalName,
    mime: cloudinaryFile.mime,
    size: cloudinaryFile.size
  });
});
