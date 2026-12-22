process.env.NODE_ENV = 'test';

const test = require('node:test');
const assert = require('node:assert/strict');
const express = require('express');
const http = require('node:http');
const { globalLimiter } = require('../Middleware/rateLimiters');

test('global API limiter permits normal requests beyond the old 100-request ceiling', async (t) => {
  const app = express();
  app.get('/api/test', globalLimiter, (_req, res) => res.sendStatus(204));
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve, reject) => {
    server.close((error) => error ? reject(error) : resolve());
  }));
  const url = `http://127.0.0.1:${server.address().port}/api/test`;

  for (let index = 0; index < 101; index++) {
    const response = await fetch(url);
    assert.equal(response.status, 204);
  }
});
