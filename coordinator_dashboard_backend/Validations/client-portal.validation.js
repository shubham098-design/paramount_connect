const { z } = require('zod');

const location = z.object({
  latitude: z.number().finite().min(-90).max(90),
  longitude: z.number().finite().min(-180).max(180)
}).strict();

module.exports = {
  profileUpdate: z.object({
    name: z.string().trim().min(2).max(160),
    city: z.string().trim().min(2).max(100),
    proposalCity: z.string().trim().min(2).max(100),
    proposalLocation: z.string().trim().min(2).max(100),
    proposalType: z.string().trim().min(2).max(120),
    mobile: z.string().trim().min(10).max(16).optional(),
    email: z.string().trim().email().max(254).optional()
  }).strict(),
  location,
  liveLocationStart: z.object({ consent: z.literal(true), location }).strict(),
  shareRequest: z.object({
    items: z.array(z.enum(['gst', 'pan', 'bank', 'profile', 'agreement']))
      .min(1)
      .max(5)
  }).strict()
};
