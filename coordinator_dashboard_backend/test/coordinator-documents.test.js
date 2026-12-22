process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/coordinator-documents-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Coordinator = require('../Models/coordinator.model');
const Document = require('../Models/document.model');
const Settings = require('../Models/settings.model');
const AuditLog = require('../Models/audit.model');
const storage = require('../Services/storage.service');
const controller = require('../Controllers/coordinator.controller');

test('coordinator document upload stores PDF metadata through Cloudinary', async (t) => {
  const originals = {
    coordinatorFindOne: Coordinator.findOne,
    documentFindOne: Document.findOne,
    documentFindOneAndUpdate: Document.findOneAndUpdate,
    saveCloudinary: storage.saveCloudinary,
    delete: storage.delete,
    auditCreate: AuditLog.create
  };
  let uploadedFile;
  let update;
  t.after(() => {
    Coordinator.findOne = originals.coordinatorFindOne;
    Document.findOne = originals.documentFindOne;
    Document.findOneAndUpdate = originals.documentFindOneAndUpdate;
    storage.saveCloudinary = originals.saveCloudinary;
    storage.delete = originals.delete;
    AuditLog.create = originals.auditCreate;
  });

  Coordinator.findOne = () => ({
    populate: async () => ({ _id: 'coordinator-id' })
  });
  Document.findOne = async () => ({
    file: { storageKey: 'cloudinary:raw:pdf:pesi/uploads/old.pdf' }
  });
  Document.findOneAndUpdate = async (_filter, value) => {
    update = value;
    return {
      _id: 'document-id',
      type: 'signed_agreement',
      status: 'uploaded'
    };
  };
  storage.saveCloudinary = async (file) => {
    uploadedFile = file;
    return {
      storageKey: 'cloudinary:raw:pdf:pesi/uploads/new.pdf',
      originalName: file.originalname,
      mime: file.mimetype,
      size: file.size
    };
  };
  storage.delete = async () => {};
  AuditLog.create = async () => {};

  const result = await new Promise((resolve, reject) => {
    controller.uploadDocument(
      {
        user: { _id: 'user-id' },
        params: { type: 'signed_agreement' },
        file: {
          originalname: 'agreement.pdf',
          mimetype: 'application/pdf',
          size: 12,
          buffer: Buffer.from('%PDF-1.7')
        },
        ip: '127.0.0.1'
      },
      {
        status(code) {
          this.statusCode = code;
          return this;
        },
        json(body) {
          resolve({ statusCode: this.statusCode, body });
        }
      },
      reject
    );
  });

  assert.equal(result.statusCode, 201);
  assert.equal(uploadedFile.originalname, 'agreement.pdf');
  assert.equal(update.$set.file.storageKey, 'cloudinary:raw:pdf:pesi/uploads/new.pdf');
  assert.equal(update.$set.status, 'uploaded');
  assert.equal(result.body.data.type, 'signed_agreement');
});

test('coordinator document list returns database statuses and review notes', async (t) => {
  const originals = {
    coordinatorFindOne: Coordinator.findOne,
    settingsFindOne: Settings.findOne,
    documentFind: Document.find
  };
  t.after(() => {
    Coordinator.findOne = originals.coordinatorFindOne;
    Settings.findOne = originals.settingsFindOne;
    Document.find = originals.documentFind;
  });

  Coordinator.findOne = () => ({
    populate: async () => ({ _id: 'coordinator-id' })
  });
  Settings.findOne = async () => ({
    requiredDocuments: ['signed_agreement', 'educational_certificate']
  });
  Document.find = async () => [{
    type: 'signed_agreement',
    status: 'rejected',
    file: { originalName: 'agreement.pdf' },
    reviewNote: 'Please upload a signed copy'
  }];

  const result = await new Promise((resolve, reject) => {
    controller.documents(
      { user: { _id: 'user-id' } },
      {
        status(code) {
          this.statusCode = code;
          return this;
        },
        json(body) {
          resolve(body);
        }
      },
      reject
    );
  });

  assert.deepEqual(result.data.items, [
    {
      type: 'signed_agreement',
      status: 'rejected',
      documentId: undefined,
      fileName: 'agreement.pdf',
      reviewNote: 'Please upload a signed copy'
    },
    {
      type: 'educational_certificate',
      status: 'missing',
      documentId: undefined,
      fileName: undefined,
      reviewNote: undefined
    }
  ]);
});
