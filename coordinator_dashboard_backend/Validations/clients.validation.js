const { z } = require('zod');

const objectId = z.string().regex(/^[a-f\d]{24}$/i, 'Invalid ID');
const clientFields = {
  name: z.string().trim().min(2).max(160),
  city: z.string().trim().min(2).max(100),
  proposalCity: z.string().trim().min(2).max(100),
  proposalLocation: z.string().trim().min(2).max(100),
  proposalType: z.string().trim().min(2).max(120),
  gender: z.array(z.enum(['male', 'female'])).max(2).optional(),
  mobile: z.string().trim().min(10).max(16),
  email: z.string().trim().email().max(254),
  contactPrivacy: z.boolean().optional()
};

module.exports = {
  create: z.object(clientFields).strict(),
  update: z.object({
    name: clientFields.name.optional(),
    city: clientFields.city.optional(),
    proposalCity: clientFields.proposalCity.optional(),
    proposalLocation: clientFields.proposalLocation.optional(),
    proposalType: clientFields.proposalType.optional(),
    gender: clientFields.gender,
    mobile: clientFields.mobile.optional(),
    email: clientFields.email.optional(),
    contactPrivacy: clientFields.contactPrivacy
  }).strict().refine((value) => Object.keys(value).length > 0, 'At least one field is required'),
  params: z.object({ id: objectId }).strict(),
  list: z.object({
    page: z.coerce.number().int().positive().optional(),
    limit: z.coerce.number().int().positive().max(100).optional(),
    search: z.string().trim().max(100).optional(),
    call: z.enum(['pending', 'scheduled', 'due', 'done']).optional()
  }).strict()
};
