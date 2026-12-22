const { z } = require('zod');

const schema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  PORT: z.coerce.number().int().positive().default(4000),
  MONGO_URI: z.string().min(1),
  DNS_SERVERS: z.string().default(''),
  CORS_ORIGINS: z.string().default(''),
  JWT_ACCESS_SECRET: z.string().min(32),
  JWT_REFRESH_SECRET: z.string().min(32),
  ENCRYPTION_KEY: z.string().length(32),
  SMTP_HOST: z.string().default(''),
  SMTP_PORT: z.coerce.number().int().positive().default(587),
  SMTP_SECURE: z.enum(['true', 'false']).default('false'),
  SMTP_USER: z.string().default(''),
  SMTP_PASS: z.string().default(''),
  SMTP_FROM: z.string().default(''),
  UPLOAD_DIR: z.string().default('uploads'),
  STORAGE_PROVIDER: z.enum(['local', 'cloudinary']).default('local'),
  CLOUDINARY_URL: z.string().optional()
}).superRefine((config, context) => {
  if (config.STORAGE_PROVIDER === 'cloudinary' && !config.CLOUDINARY_URL) {
    context.addIssue({
      code: 'custom',
      path: ['CLOUDINARY_URL'],
      message: 'is required when STORAGE_PROVIDER is cloudinary'
    });
    return;
  }
  if (config.STORAGE_PROVIDER === 'cloudinary') {
    try {
      const cloudinaryUrl = new URL(config.CLOUDINARY_URL);
      if (cloudinaryUrl.protocol !== 'cloudinary:'
          || !cloudinaryUrl.username
          || !cloudinaryUrl.password
          || !cloudinaryUrl.hostname) {
        throw new Error('incomplete Cloudinary URL');
      }
    } catch (_error) {
      context.addIssue({
        code: 'custom',
        path: ['CLOUDINARY_URL'],
        message: 'must be a valid cloudinary://<api_key>:<api_secret>@<cloud_name> URL'
      });
    }
  }
});

const parsed = schema.safeParse(process.env);
if (!parsed.success) {
  const details = parsed.error.issues.map((issue) => `${issue.path.join('.')}: ${issue.message}`).join('; ');
  throw new Error(`Invalid environment configuration: ${details}`);
}

module.exports = Object.freeze({
  ...parsed.data,
  dnsServers: parsed.data.DNS_SERVERS.split(',').map((server) => server.trim()).filter(Boolean),
  corsOrigins: parsed.data.CORS_ORIGINS.split(',').map((origin) => origin.trim()).filter(Boolean)
});
