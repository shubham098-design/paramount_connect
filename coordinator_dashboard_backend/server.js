require('dotenv').config();
const http = require('http');
const path = require('path');
const fs = require('fs/promises');
const env = require('./Config/env');
const { configureDns } = require('./Config/dns');
const { connectDatabase } = require('./Config/db');

async function start() {
  configureDns(env.dnsServers);
  if (env.STORAGE_PROVIDER === 'local') {
    await fs.mkdir(path.resolve(process.cwd(), env.UPLOAD_DIR), { recursive: true });
  }
  await connectDatabase(env.MONGO_URI);
  const app = require('./app');
  const server = http.createServer(app);
  await new Promise((resolve, reject) => {
    server.once('error', reject);
    server.listen(env.PORT, () => {
      server.removeListener('error', reject);
      console.log(`PESI API listening on port ${env.PORT}`);
      resolve();
    });
  });

  let shuttingDown = false;
  const shutdown = (signal) => {
    if (shuttingDown) return;
    shuttingDown = true;
    console.log(`${signal} received; closing server`);
    server.close(async (error) => {
      if (error) {
        console.error('HTTP server shutdown failed', error);
        process.exitCode = 1;
      }
      const mongoose = require('mongoose');
      await mongoose.disconnect();
    });
  };
  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}

start().catch((error) => {
  if (error.code === 'EADDRINUSE') {
    console.error(`Port ${env.PORT} is already in use. Stop the other process or set PORT to an available port in .env.`);
  } else {
    console.error('Failed to start PESI API', error.message);
  }
  require('mongoose').disconnect()
    .catch((disconnectError) => {
      console.error('MongoDB disconnect failed after startup error', disconnectError.message);
    })
    .finally(() => {
      process.exitCode = 1;
    });
});
