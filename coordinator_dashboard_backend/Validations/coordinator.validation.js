const { z } = require('zod');

const locationSchema = z.object({
  latitude: z.number().finite().min(-90).max(90),
  longitude: z.number().finite().min(-180).max(180)
}).strict();

module.exports = {
  pagination: z.object({
    page: z.coerce.number().int().positive().optional(),
    limit: z.coerce.number().int().positive().max(100).optional(),
    search: z.string().trim().max(100).optional()
  }).strict(),
  location: locationSchema,
  liveLocationStart: z.object({
    consent: z.literal(true),
    location: locationSchema
  }).strict(),
  type: z.object({
    type: z.enum(['signed_agreement', 'educational_certificate', 'gst_professional_certificate'])
  }).strict(),
  shareRequest: z.object({
    items: z.array(z.enum(['gst', 'pan', 'bank', 'profile', 'agreement'])).min(1).max(5)
  }).strict(),
  credentialKey: z.object({
    key: z.enum(['gst', 'pan', 'bank', 'profile', 'agreement'])
  }).strict(),
  profileUpdate: z.object({
    fullName: z.string().trim().min(2).max(120),
    fatherName: z.string().trim().min(2).max(120),
    dateOfBirth: z.iso.date().refine(
      (value) => value <= new Date().toISOString().slice(0, 10),
      'Date of birth cannot be in the future'
    ),
    gender: z.enum(['Male', 'Female', 'Transgender']),
    maritalStatus: z.string().trim().max(40),
    bloodGroup: z.string().trim().max(5),
    emergencyContactNumber: z.string().trim().min(10).max(16),
    permanentAddress: z.string().trim().min(5).max(500),
    communicationAddress: z.string().trim().min(5).max(500),
    city: z.string().trim().min(2).max(100),
    operatingStates: z.array(z.string().trim().min(1)).min(1).max(20)
      .refine((states) => new Set(states).size === states.length, 'Operating states must be unique')
  }).strict()
};
