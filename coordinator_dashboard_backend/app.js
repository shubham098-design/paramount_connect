const express = require('express');
const mongoose = require('mongoose');
const helmet = require('helmet');
const cors = require('cors');
const compression = require('compression');
const mongoSanitize = require('express-mongo-sanitize');
const hpp = require('hpp');
const morgan = require('morgan');
const env = require('./Config/env');
const { API_PREFIX } = require('./Config/constants');
const AppError = require('./Utils/AppError');
const { success } = require('./Utils/response');
const { globalLimiter } = require('./Middleware/rateLimiters');
const errorHandler = require('./Middleware/errorHandler');

const app = express();
const API_PREFIXES = [API_PREFIX, '/api'];

morgan.token('safe-path', (req) => req.path);
app.use(morgan(':method :safe-path :status :response-time ms'));
app.use(helmet());
app.use(cors({
  origin(origin, callback) {
    if (!origin || env.corsOrigins.includes(origin)) return callback(null, true);
    return callback(new AppError('Origin not allowed', 403, 'CORS_ORIGIN_DENIED'));
  },
  credentials: true
}));
app.use(compression());
app.use(globalLimiter);

for (const prefix of API_PREFIXES) {
  app.use(`${prefix}/auth/register/step1`, express.json({ limit: '5mb' }));
}
app.use(express.json({ limit: '1mb' }));
app.use(mongoSanitize());
app.use(hpp());

app.get('/health', (_req, res) => success(res, 'Service is healthy', { status: 'ok' }));
app.get('/health/ready', async (_req, res) => {
  const connection = mongoose.connection;
  if (connection.readyState !== 1 || !connection.db) {
    return res.status(503).json({
      success: false,
      message: 'Database is unavailable',
      code: 'DATABASE_UNAVAILABLE'
    });
  }

  try {
    await connection.db.admin().ping();
  } catch (error) {
    console.error('Database readiness probe failed:', error.code || error.name);
    return res.status(503).json({
      success: false,
      message: 'Database is unavailable',
      code: 'DATABASE_UNAVAILABLE'
    });
  }
  return success(res, 'Service is ready', { status: 'ok' });
});

for (const prefix of API_PREFIXES) {
  app.use(`${prefix}/config`, require('./Routes/config-public.routes'));
  app.use(`${prefix}/auth`, require('./Routes/auth.routes'));
  app.use(`${prefix}/coordinator`, require('./Routes/coordinator.routes'));
  app.use(`${prefix}/coordinator/clients`, require('./Routes/clients.routes'));
  app.use(`${prefix}/client`, require('./Routes/client-portal.routes'));
  app.use(`${prefix}/admin`, require('./Routes/admin.routes'));
}

app.use((_req, _res, next) => next(new AppError('Route not found', 404, 'NOT_FOUND')));
app.use(errorHandler);

module.exports = app;

