const { z } = require('zod');

const objectId = z.string().regex(/^[a-f\d]{24}$/i, 'Invalid ID');
const key = z.enum(['gst', 'pan', 'bank', 'profile', 'agreement']);
const page = z.coerce.number().int().positive().optional();
const limit = z.coerce.number().int().positive().max(100).optional();

module.exports = {
  id: z.object({ id: objectId }).strict(),
  coordinatorId: z.object({ coordinatorId: objectId }).strict(),
  document: z.object({
    id: objectId,
    type: z.enum(['signed_agreement', 'educational_certificate', 'gst_professional_certificate']),
    decision: z.enum(['verify', 'reject'])
  }).strict(),
  documentPick: z.object({
    id: objectId,
    type: z.enum(['signed_agreement', 'educational_certificate', 'gst_professional_certificate'])
  }).strict(),
  paramsKey: z.object({ key }).strict(),
  query: z.object({ page, limit, search: z.string().trim().max(100).optional(), status: z.string().trim().max(40).optional() }).strict(),
  listQuery: z.object({ page, limit }).strict(),
  referralRequestQuery: z.object({
    page,
    limit,
    status: z.enum(['pending', 'referral_sent']).optional()
  }).strict(),
  coordinatorQuery: z.object({
    page,
    limit,
    search: z.string().trim().max(100).optional(),
    status: z.enum(['pending_referral', 'referral_sent', 'active', 'suspended']).optional()
  }).strict(),
  clientQuery: z.object({
    page,
    limit,
    search: z.string().trim().max(100).optional(),
    directDeal: z.enum(['clear', 'overlap', 'under_review']).optional(),
    call: z.enum(['pending', 'scheduled', 'due', 'done']).optional()
  }).strict(),
  referralQuery: z.object({
    page,
    limit,
    status: z.enum(['unused', 'used', 'expired', 'revoked']).optional()
  }).strict(),
  issueReferral: z.object({
    applicantId: objectId.optional(),
    mobile: z.string().trim().min(10).max(16).optional(),
    email: z.string().trim().email().max(254).optional(),
    name: z.string().trim().max(120).optional(),
    city: z.string().trim().max(100).optional(),
    role: z.enum(['coordinator', 'client']).optional()
  }).strict().refine((value) => value.applicantId || value.email, 'Applicant ID or email is required'),
  revokeReferral: z.object({ id: objectId }).strict(),
  coordinatorStatus: z.object({ status: z.enum(['pending_referral', 'referral_sent', 'active', 'suspended']) }).strict(),
  accountStatus: z.object({ status: z.enum(['active', 'disabled']) }).strict(),
  reviewDocument: z.object({ note: z.string().trim().max(500).optional() }).strict(),
  shareQuery: z.object({ page, limit, status: z.enum(['pending', 'approved', 'rejected']).optional() }).strict(),
  shareDecision: z.object({ id: objectId, decision: z.enum(['approve', 'reject']) }).strict(),
  shareReason: z.object({ reason: z.string().trim().max(500).optional() }).strict(),
  emailTrigger: z.object({ key: z.enum(['missing_certificate', 'call_due']) }).strict(),
  directDealCreate: z.object({
    companyName: z.string().trim().min(2).max(160),
    mobile: z.string().trim().min(10).max(16).optional(),
    note: z.string().trim().max(500).optional()
  }).strict(),
  directDealUpdate: z.object({
    companyName: z.string().trim().min(2).max(160).optional(),
    mobile: z.string().trim().min(10).max(16).optional(),
    note: z.string().trim().max(500).optional()
  }).strict().refine((value) => Object.keys(value).length > 0),
  directDealQuery: z.object({ page, limit, search: z.string().trim().max(100).optional() }).strict(),
  directDealStatus: z.object({
    status: z.enum(['clear', 'overlap', 'under_review']),
    incentiveReduced: z.boolean(),
    note: z.string().trim().max(500).optional()
  }).strict(),
  callUpdate: z.object({
    callStatus: z.enum(['pending', 'scheduled', 'due', 'done']),
    callScheduledAt: z.coerce.date().optional()
  }).strict(),
  proposalUpdate: z.object({
    proposalStatus: z.enum(['under_review', 'approved', 'active', 'rejected']).optional(),
    agreementStatus: z.enum(['pending', 'signed']).optional()
  }).strict().refine((value) => Object.keys(value).length > 0),
  credentialUpdate: z.object({
    label: z.string().trim().min(1).max(120).optional(),
    value: z.string().trim().max(1000).optional(),
    coordinatorCanRequest: z.union([
      z.boolean(),
      z.enum(['true', 'false']).transform((value) => value === 'true')
    ]).optional()
  }).strict(),
  settings: z.object({
    allowedStates: z.array(z.string().trim().min(1).max(100)).min(1).optional(),
    maxOperatingStates: z.number().int().min(1).max(20).optional(),
    conferenceCallDays: z.number().int().min(1).max(365).optional(),
    requiredDocuments: z.array(z.enum(['signed_agreement', 'educational_certificate', 'gst_professional_certificate'])).optional(),
    scopeOfWorkText: z.string().trim().max(5000).optional(),
    adminOtpRequired: z.boolean().optional()
  }).strict().refine((value) => Object.keys(value).length > 0)
};
