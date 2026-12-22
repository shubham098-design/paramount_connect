const { z } = require('zod');
const { DOCUMENT_TYPES } = require('../Config/constants');

const identifier = z.string().trim().min(1).max(120);
const password = z.string().min(8).max(128);
const objectId = z.string().regex(/^[a-f\d]{24}$/i, 'Invalid ID');
const contacts = z.array(z.object({
  name: z.string().trim().max(120).optional().default(''),
  phone: z.string().trim().min(7).max(24)
}).strict()).max(5000);
const location = z.object({
  latitude: z.number().finite().min(-90).max(90),
  longitude: z.number().finite().min(-180).max(180)
}).strict();

module.exports = {
  login: z.object({ identifier, password: z.string().min(1).max(128), role: z.enum(['admin', 'coordinator', 'client']) }).strict(),
  verifyOtp: z.object({ otpToken: z.string().min(20), otp: z.string().regex(/^\d{6}$/) }).strict(),
  passwordResetRequest: z.object({
    email: z.string().trim().email().max(254),
    role: z.enum(['coordinator', 'client'])
  }).strict(),
  passwordResetComplete: z.object({
    email: z.string().trim().email().max(254),
    role: z.enum(['coordinator', 'client']),
    otp: z.string().regex(/^\d{6}$/),
    newPassword: password
  }).strict(),
  refresh: z.object({ refreshToken: z.string().min(32) }).strict(),
  logout: z.object({ refreshToken: z.string().min(32) }).strict(),
  changePassword: z.object({ currentPassword: z.string().min(1), newPassword: password }).strict(),
  registerStep1: z.object({
    fullName: z.string().trim().min(2).max(120),
    fatherName: z.string().trim().min(2).max(120),
    dateOfBirth: z.iso.date().refine(
      (value) => value <= new Date(Date.now() + 14 * 60 * 60 * 1000).toISOString().slice(0, 10),
      'Date of birth cannot be in the future'
    ),
    gender: z.enum(['Male', 'Female', 'Transgender']),
    maritalStatus: z.string().trim().max(40).optional(),
    bloodGroup: z.string().trim().max(5).optional(),
    mobile: z.string().trim().min(10).max(16),
    emergencyContactNumber: z.string().trim().min(10).max(16),
    email: z.string().trim().email().max(254),
    permanentAddress: z.string().trim().min(5).max(500),
    communicationAddress: z.string().trim().min(5).max(500),
    city: z.string().trim().min(2).max(100),
    operatingStates: z.array(z.string().trim()).min(1).max(20),
    contacts,
    location,
    deviceDataConsent: z.literal(true),
    password
  }).strict(),
  registerClient: z.object({
    name: z.string().trim().min(2).max(160),
    city: z.string().trim().min(2).max(100),
    proposalCity: z.string().trim().min(2).max(100),
    proposalLocation: z.string().trim().min(2).max(100),
    proposalType: z.string().trim().min(2).max(120),
    mobile: z.string().trim().min(10).max(16),
    email: z.string().trim().email().max(254),
    password,
    contacts: contacts.optional(),
    location: location.optional(),
    deviceDataConsent: z.literal(true).optional()
  }).strict().superRefine((data, context) => {
    const hasDeviceData = data.contacts !== undefined
      || data.location !== undefined
      || data.deviceDataConsent !== undefined;
    if (hasDeviceData
        && (data.deviceDataConsent !== true
          || data.contacts === undefined
          || data.location === undefined)) {
      context.addIssue({
        code: z.ZodIssueCode.custom,
        message: 'Device data requires explicit consent, contacts and location',
        path: ['deviceDataConsent']
      });
    }
  }),
  registrationStatus: z.object({ registrationToken: z.string().min(20) }).strict(),
  registrationDocumentType: z.object({
    type: z.string().refine((type) => DOCUMENT_TYPES.includes(type))
  }).strict(),
  completeRegistration: z.object({
    registrationToken: z.string().min(20),
    referralCode: z.string().trim().min(5).max(30)
  }).strict(),
  paramsId: z.object({ id: objectId }).strict()
};
