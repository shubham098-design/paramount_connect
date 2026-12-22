process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/db-init-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const mongoose = require('mongoose');
const { connectDatabase } = require('../Config/db');

test('database initialization provisions indexes when collections are missing', async (t) => {
  const originals = {
    connect: mongoose.connect,
    set: mongoose.set,
    collection: mongoose.connection.collection,
    db: mongoose.connection.db
  };
  const createdIndexes = [];
  const collectionNames = new Set();
  mongoose.connect = async () => {};
  mongoose.set = () => mongoose;
  mongoose.connection.db = {
    listCollections: ({ name }) => ({
      hasNext: async () => collectionNames.has(name)
    })
  };
  mongoose.connection.collection = (name) => ({
    indexes: async () => {
      collectionNames.add(name);
      return [];
    },
    createIndex: async (keys, options) => {
      collectionNames.add(name);
      createdIndexes.push({ name, keys, options });
    }
  });
  t.after(() => {
    mongoose.connect = originals.connect;
    mongoose.set = originals.set;
    mongoose.connection.collection = originals.collection;
    mongoose.connection.db = originals.db;
  });

  await connectDatabase('mongodb://localhost/test');

  assert.deepEqual(createdIndexes.map(({ name }) => name), [
    'users',
    'users',
    'clients'
  ]);
  assert.deepEqual(createdIndexes[2], {
    name: 'clients',
    keys: { user: 1 },
    options: { unique: true, sparse: true }
  });
});

test('database initialization replaces incompatible unique indexes', async (t) => {
  const originals = {
    connect: mongoose.connect,
    set: mongoose.set,
    collection: mongoose.connection.collection,
    db: mongoose.connection.db
  };
  const droppedIndexes = [];
  const collectionNames = new Set(['users', 'clients']);
  mongoose.connect = async () => {};
  mongoose.set = () => mongoose;
  mongoose.connection.db = {
    listCollections: ({ name }) => ({
      hasNext: async () => collectionNames.has(name)
    })
  };
  mongoose.connection.collection = (name) => ({
    indexes: async () => name === 'users'
      ? [
          { name: 'email_1', unique: true },
          { name: 'mobile_1', unique: true }
        ]
      : [{ name: 'user_1', unique: true, sparse: false }],
    dropIndex: async (indexName) => droppedIndexes.push({ name, indexName }),
    createIndex: async () => {}
  });
  t.after(() => {
    mongoose.connect = originals.connect;
    mongoose.set = originals.set;
    mongoose.connection.collection = originals.collection;
    mongoose.connection.db = originals.db;
  });

  await connectDatabase('mongodb://localhost/test');

  assert.deepEqual(droppedIndexes, [
    { name: 'users', indexName: 'email_1' },
    { name: 'users', indexName: 'mobile_1' },
    { name: 'clients', indexName: 'user_1' }
  ]);
});
