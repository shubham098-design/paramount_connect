const test = require('node:test');
const assert = require('node:assert/strict');

process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/shared-documents-test';
process.env.JWT_ACCESS_SECRET = 'test-access-secret-for-shared-documents';
process.env.JWT_REFRESH_SECRET = 'test-refresh-secret-for-shared-documents';
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const Client = require('../Models/client.model');
const CompanyCredential = require('../Models/company-credential.model');
const ShareRequest = require('../Models/share-request.model');
const controller = require('../Controllers/client-portal.controller');

test('client shared documents expose file availability only after approval', async (t) => {
  const originals = {
    clientFindOne: Client.findOne,
    shareFind: ShareRequest.find,
    credentialFind: CompanyCredential.find
  };
  t.after(() => {
    Client.findOne = originals.clientFindOne;
    ShareRequest.find = originals.shareFind;
    CompanyCredential.find = originals.credentialFind;
  });

  const requests = [
    { items: ['gst'], status: 'pending' },
    { items: ['pan'], status: 'approved' },
    { items: ['profile'], status: 'rejected' }
  ];
  const credentials = [
    {
      key: 'gst',
      label: 'DEMO Company GST',
      file: {
        storageKey: 'cloudinary:raw:pdf:pesi/uploads/demo-gst.pdf',
        url: 'https://res.cloudinary.test/demo-gst.pdf'
      }
    },
    {
      key: 'pan',
      label: 'DEMO Company PAN',
      file: {
        storageKey: 'cloudinary:raw:pdf:pesi/uploads/demo-pan.pdf',
        url: 'https://res.cloudinary.test/demo-pan.pdf',
        originalName: 'demo-pan.pdf',
        mime: 'application/pdf'
      }
    },
    { key: 'profile', label: 'DEMO Company Profile' }
  ];

  Client.findOne = () => ({
    populate: async () => ({ _id: 'client-id' })
  });
  ShareRequest.find = () => ({
    select: async () => requests
  });
  CompanyCredential.find = () => ({
    select: async () => credentials
  });

  const response = await new Promise((resolve, reject) => {
    controller.sharedDocuments(
      { user: { _id: 'user-id' } },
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

  assert.deepEqual(
    response.data.items.map((item) => ({
      key: item.key,
      status: item.status,
      fileAvailable: item.fileAvailable,
      fileName: item.fileName,
      mimeType: item.mimeType
    })),
    [
      {
        key: 'gst',
        status: 'awaiting_admin',
        fileAvailable: false,
        fileName: undefined,
        mimeType: undefined
      },
      {
        key: 'pan',
        status: 'available',
        fileAvailable: true,
        fileName: 'demo-pan.pdf',
        mimeType: 'application/pdf'
      },
      {
        key: 'profile',
        status: 'rejected',
        fileAvailable: false,
        fileName: undefined,
        mimeType: undefined
      }
    ]
  );
  assert.equal('fileUrl' in response.data.items[1], false);
  assert.equal('url' in response.data.items[1], false);
});
