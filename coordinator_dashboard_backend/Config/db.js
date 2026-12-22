const mongoose = require('mongoose');

async function indexesForExistingCollection(name) {
  const cursor = mongoose.connection.db.listCollections({ name }, { nameOnly: true });
  if (!await cursor.hasNext()) return [];
  return mongoose.connection.collection(name).indexes();
}

async function connectDatabase(uri) {
  mongoose.set('strictQuery', true);
  await mongoose.connect(uri);
  const users = mongoose.connection.collection('users');
  const indexes = await indexesForExistingCollection('users');
  for (const indexName of ['email_1', 'mobile_1']) {
    const index = indexes.find((item) => item.name === indexName);
    if (index?.unique) await users.dropIndex(indexName);
  }
  await users.createIndex({ email: 1 }, { sparse: true });
  await users.createIndex({ mobile: 1 }, { sparse: true });
  const clients = mongoose.connection.collection('clients');
  const clientIndexes = await indexesForExistingCollection('clients');
  const clientUserIndex = clientIndexes.find((item) => item.name === 'user_1');
  if (clientUserIndex?.unique && !clientUserIndex.sparse) {
    await clients.dropIndex('user_1');
  }
  await clients.createIndex({ user: 1 }, { unique: true, sparse: true });
  console.log('MongoDB connected');
}

module.exports = { connectDatabase };
