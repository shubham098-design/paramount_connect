process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/coordinator-share-request-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const Coordinator = require('../Models/coordinator.model');
const CompanyCredential = require('../Models/company-credential.model');
const ShareRequest = require('../Models/share-request.model');
const AuditLog = require('../Models/audit.model');
const storage = require('../Services/storage.service');
const { encrypt } = require('../Services/crypto.service');
const schemas = require('../Validations/coordinator.validation');
const controller = require('../Controllers/coordinator.controller');

function invoke(handler, request, response = {}) {
  return new Promise((resolve, reject) => {
    handler(request, {
      status(code) {
        this.statusCode = code;
        return this;
      },
      json(body) {
        resolve({ ...response, statusCode: this.statusCode, body });
      },
      type(value) {
        response.mimeType = value;
        return this;
      },
      set(name, value) {
        response.headers = { ...response.headers, [name]: value };
        return this;
      },
      send(body) {
        resolve({ ...response, statusCode: this.statusCode, body });
      }
    }, reject);
  });
}

function stubActiveCoordinator(t, coordinator) {
  const originalFindOne = Coordinator.findOne;
  Coordinator.findOne = (query) => {
    assert.deepEqual(query, {
      user: 'user-id',
      status: 'active'
    });
    return {
      populate: async (path) => {
        assert.equal(path, 'referralCode');
        return coordinator;
      }
    };
  };
  t.after(() => {
    Coordinator.findOne = originalFindOne;
  });
}

test('coordinator self-share request does not require or attach a client', async (t) => {
  const originals = {
    credentialFind: CompanyCredential.find,
    shareExists: ShareRequest.exists,
    shareCreate: ShareRequest.create,
    auditCreate: AuditLog.create
  };
  t.after(() => {
    CompanyCredential.find = originals.credentialFind;
    ShareRequest.exists = originals.shareExists;
    ShareRequest.create = originals.shareCreate;
    AuditLog.create = originals.auditCreate;
  });
  stubActiveCoordinator(t, { _id: 'coordinator-id' });

  let created;
  CompanyCredential.find = () => ({
    select: async () => [{ key: 'gst', coordinatorCanRequest: true }]
  });
  ShareRequest.exists = async () => false;
  ShareRequest.create = async (value) => {
    created = value;
    return { _id: 'share-id', ...value };
  };
  AuditLog.create = async () => ({});

  assert.equal(schemas.shareRequest.safeParse({ items: ['gst'] }).success, true);
  assert.equal(
    schemas.shareRequest.safeParse({ clientId: '0123456789abcdef01234567', items: ['gst'] }).success,
    false
  );
  const response = await invoke(controller.createShareRequest, {
    body: { items: ['gst'] },
    user: { _id: 'user-id', role: 'coordinator' },
    ip: '127.0.0.1'
  });

  assert.equal(response.body.success, true);
  assert.deepEqual(created, {
    coordinator: 'coordinator-id',
    items: ['gst'],
    status: 'pending'
  });
  assert.notEqual(ShareRequest.schema.path('client').options.required, true);
});

test('coordinator credentials reveal values only for approved self-requests', async (t) => {
  const originals = {
    credentialFind: CompanyCredential.find,
    shareFind: ShareRequest.find
  };
  t.after(() => {
    CompanyCredential.find = originals.credentialFind;
    ShareRequest.find = originals.shareFind;
  });
  stubActiveCoordinator(t, { _id: 'coordinator-id' });

  CompanyCredential.find = () => ({
    select: async () => [
      {
        key: 'gst',
        label: 'Company GST',
        valueEncrypted: encrypt('GST-SECRET'),
        valueMasked: '****1234',
        coordinatorCanRequest: true,
        file: { storageKey: 'gst.pdf', originalName: 'gst.pdf', mime: 'application/pdf' }
      },
      {
        key: 'pan',
        label: 'Company PAN',
        valueEncrypted: encrypt('PAN-SECRET'),
        valueMasked: '****5678',
        coordinatorCanRequest: true
      }
    ]
  });
  ShareRequest.find = (query) => {
    assert.deepEqual(query, { coordinator: 'coordinator-id', client: null });
    return {
      select: async () => [
        { items: ['gst'], status: 'approved' },
        { items: ['pan'], status: 'pending' }
      ]
    };
  };

  const response = await invoke(controller.credentials, {
    user: { _id: 'user-id', role: 'coordinator' }
  });

  assert.deepEqual(
    response.body.data.items.map((item) => ({
      key: item.key,
      value: item.value,
      requestStatus: item.requestStatus,
      fileName: item.fileName
    })),
    [
      { key: 'gst', value: 'GST-SECRET', requestStatus: 'approved', fileName: 'gst.pdf' },
      { key: 'pan', value: '****5678', requestStatus: 'pending', fileName: undefined }
    ]
  );
});

test('coordinator credential files require an approved self-request', async (t) => {
  const originals = {
    shareExists: ShareRequest.exists,
    credentialFindOne: CompanyCredential.findOne,
    storageRead: storage.read
  };
  t.after(() => {
    ShareRequest.exists = originals.shareExists;
    CompanyCredential.findOne = originals.credentialFindOne;
    storage.read = originals.storageRead;
  });
  stubActiveCoordinator(t, { _id: 'coordinator-id' });

  ShareRequest.exists = async (query) => {
    assert.deepEqual(query, {
      coordinator: 'coordinator-id',
      client: null,
      status: 'approved',
      items: 'gst'
    });
    return true;
  };
  CompanyCredential.findOne = async () => ({
    file: {
      storageKey: 'gst.pdf',
      originalName: 'gst.pdf',
      mime: 'application/pdf'
    }
  });
  storage.read = async (storageKey) => {
    assert.equal(storageKey, 'gst.pdf');
    return Buffer.from('approved file');
  };

  const response = await invoke(
    controller.credentialFile,
    {
      params: { key: 'gst' },
      user: { _id: 'user-id', role: 'coordinator' }
    },
    {}
  );

  assert.equal(response.mimeType, 'application/pdf');
  assert.equal(response.headers['Content-Disposition'], 'attachment; filename="gst.pdf"');
  assert.equal(response.body.toString(), 'approved file');
});
