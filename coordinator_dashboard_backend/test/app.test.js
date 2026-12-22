process.env.NODE_ENV = 'test';
process.env.MONGO_URI = 'mongodb://127.0.0.1:27017/pesi-test';
process.env.JWT_ACCESS_SECRET = 'a'.repeat(32);
process.env.JWT_REFRESH_SECRET = 'b'.repeat(32);
process.env.ENCRYPTION_KEY = 'test-only-key-for-unit-tests-123';

const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const authSchemas = require('../Validations/auth.validation');
const coordinatorSchemas = require('../Validations/coordinator.validation');
const clientsSchemas = require('../Validations/clients.validation');
const clientPortalSchemas = require('../Validations/client-portal.validation');
const app = require('../app');

test('coordinator profile update accepts registration details but rejects account fields', () => {
  const profile = {
    fullName: 'Test Coordinator',
    fatherName: 'Test Parent',
    dateOfBirth: '1990-01-01',
    gender: 'Female',
    maritalStatus: '',
    bloodGroup: '',
    emergencyContactNumber: '9876543211',
    permanentAddress: 'Test permanent address',
    communicationAddress: 'Test communication address',
    city: 'Gurugram',
    operatingStates: ['Delhi', 'Haryana']
  };
  assert.equal(coordinatorSchemas.profileUpdate.safeParse(profile).success, true);
  assert.equal(coordinatorSchemas.profileUpdate.safeParse({
    ...profile,
    operatingStates: ['Delhi', 'Delhi']
  }).success, false);
  assert.equal(coordinatorSchemas.profileUpdate.safeParse({
    ...profile,
    email: 'new@example.com'
  }).success, false);
});

test('registration accepts operating-state limits configurable up to 20', () => {
  const result = authSchemas.registerStep1.safeParse({
    fullName: 'Test Coordinator',
    fatherName: 'Test Parent',
    dateOfBirth: '1990-01-01',
    gender: 'Female',
    maritalStatus: '',
    bloodGroup: '',
    mobile: '9876543210',
    emergencyContactNumber: '9876543211',
    email: 'test@example.com',
    permanentAddress: 'Test permanent address',
    communicationAddress: 'Test communication address',
    city: 'Gurugram',
    operatingStates: ['Delhi', 'Haryana', 'Punjab', 'Rajasthan', 'Uttar Pradesh'],
    contacts: [{ name: 'Client Contact', phone: '+91 98765 43210' }],
    location: { latitude: 28.4595, longitude: 77.0266 },
    deviceDataConsent: true,
    password: 'valid-password'
  });
  assert.equal(result.success, true);
});

test('registration rejects contacts or coordinates outside the accepted bounds', () => {
  const registration = {
    fullName: 'Test Coordinator',
    fatherName: 'Test Parent',
    dateOfBirth: '1990-01-01',
    gender: 'Female',
    mobile: '9876543210',
    emergencyContactNumber: '9876543211',
    email: 'test@example.com',
    permanentAddress: 'Test permanent address',
    communicationAddress: 'Test communication address',
    city: 'Gurugram',
    operatingStates: ['Delhi'],
    contacts: [],
    location: { latitude: 28.4595, longitude: 77.0266 },
    deviceDataConsent: true,
    password: 'valid-password'
  };
  assert.equal(authSchemas.registerStep1.safeParse({
    ...registration,
    contacts: [{ phone: '12' }]
  }).success, false);
  assert.equal(authSchemas.registerStep1.safeParse({
    ...registration,
    location: { latitude: 91, longitude: 77.0266 }
  }).success, false);
  assert.equal(authSchemas.registerStep1.safeParse({
    ...registration,
    deviceDataConsent: false
  }).success, false);
});

test('self-service client registration and company requests validate their inputs', () => {
  const registration = {
    name: 'Northwind Traders',
    city: 'Delhi',
    proposalCity: 'Mumbai',
    proposalLocation: 'Maharashtra',
    proposalType: 'Consultation',
    mobile: '9876543210',
    email: 'owner@example.com',
    referralCode: 'CLIENT123',
    password: 'valid-password'
  };
  assert.equal(authSchemas.registerClient.safeParse(registration).success, true);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    deviceDataConsent: true,
    location: { latitude: 28.6, longitude: 77.2 },
    contacts: [{ name: 'Contact One', phone: '9876543210' }]
  }).success, true);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    deviceDataConsent: true,
    location: { latitude: 91, longitude: 77.2 },
    contacts: []
  }).success, false);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    location: { latitude: 28.6, longitude: 77.2 },
    contacts: []
  }).success, false);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    email: ''
  }).success, false);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    mobile: ''
  }).success, false);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    unexpected: true
  }).success, false);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    packageType: 'Normal'
  }).success, false);
  assert.equal(authSchemas.registerClient.safeParse({
    ...registration,
    targetRange: 30
  }).success, false);

  const coordinatorClient = {
    name: 'Northwind Traders',
    city: 'Delhi',
    proposalCity: 'Mumbai',
    proposalLocation: 'Maharashtra',
    proposalType: 'Consultation',
    mobile: '9876543210',
    email: 'owner@example.com'
  };
  assert.equal(clientsSchemas.create.safeParse(coordinatorClient).success, true);
  assert.equal(clientsSchemas.create.safeParse({
    ...coordinatorClient,
    mobile: ''
  }).success, false);
  assert.equal(clientsSchemas.create.safeParse({
    ...coordinatorClient,
    email: ''
  }).success, false);
  assert.equal(clientsSchemas.update.safeParse({ city: 'Delhi' }).success, true);

  assert.equal(clientPortalSchemas.shareRequest.safeParse({
    items: ['gst', 'bank']
  }).success, true);
  assert.equal(clientPortalSchemas.shareRequest.safeParse({
    items: ['unknown']
  }).success, false);
});

test('public health endpoint and standard not-found response', async (t) => {
  const server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  t.after(() => new Promise((resolve, reject) => {
    server.close((error) => error ? reject(error) : resolve());
  }));
  const base = `http://127.0.0.1:${server.address().port}`;

  const health = await fetch(`${base}/health`);
  assert.equal(health.status, 200);
  assert.deepEqual(await health.json(), {
    success: true,
    message: 'Service is healthy',
    data: { status: 'ok' }
  });

  const readiness = await fetch(`${base}/health/ready`);
  assert.equal(readiness.status, 503);
  assert.deepEqual(await readiness.json(), {
    success: false,
    message: 'Database is unavailable',
    code: 'DATABASE_UNAVAILABLE'
  });

  const missing = await fetch(`${base}/not-a-route`);
  assert.equal(missing.status, 404);
  const body = await missing.json();
  assert.equal(body.success, false);
  assert.equal(body.code, 'NOT_FOUND');

  const invalidLogin = await fetch(`${base}/api/v1/auth/login`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      identifier: '',
      password: 'short',
      role: 'unknown',
      unexpected: true
    })
  });
  assert.equal(invalidLogin.status, 400);
  const invalidLoginBody = await invalidLogin.json();
  assert.equal(invalidLoginBody.code, 'VALIDATION_ERROR');
  assert.equal(
    invalidLoginBody.message,
    'Please check the information you entered.'
  );
  assert.ok(invalidLoginBody.errors.some((error) =>
    error.message === 'Email or mobile number is required.'
  ));
  assert.doesNotMatch(
    JSON.stringify(invalidLoginBody),
    /expected string|unrecognized_keys/i
  );

  const protectedRoute = await fetch(`${base}/api/v1/coordinator/dashboard`);
  assert.equal(protectedRoute.status, 401);
  assert.equal((await protectedRoute.json()).code, 'UNAUTHORIZED');

  const coordinatorProfile = await fetch(`${base}/api/v1/coordinator/profile`);
  assert.equal(coordinatorProfile.status, 401);
  assert.equal((await coordinatorProfile.json()).code, 'UNAUTHORIZED');

  const legacyCoordinatorRoute = await fetch(`${base}/api/coordinator/id-card`);
  assert.equal(legacyCoordinatorRoute.status, 401);
  assert.equal((await legacyCoordinatorRoute.json()).code, 'UNAUTHORIZED');

  const legacyClientRoute = await fetch(`${base}/api/coordinator/clients`);
  assert.equal(legacyClientRoute.status, 401);
  assert.equal((await legacyClientRoute.json()).code, 'UNAUTHORIZED');

  const legacyRefreshRoute = await fetch(`${base}/api/auth/refresh`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({})
  });
  assert.equal(legacyRefreshRoute.status, 400);
  assert.equal((await legacyRefreshRoute.json()).code, 'VALIDATION_ERROR');

  const protectedClientCreate = await fetch(`${base}/api/v1/coordinator/clients`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      name: 'Sharma Enterprises',
      city: 'Gurugram',
      proposalCity: 'Rohtak',
      proposalLocation: 'Haryana',
      proposalType: 'Consultation'
    })
  });
  assert.equal(protectedClientCreate.status, 401);
  assert.equal((await protectedClientCreate.json()).code, 'UNAUTHORIZED');

  const protectedClientCompanyInfo = await fetch(
    `${base}/api/v1/client/company-credentials`,
  );
  assert.equal(protectedClientCompanyInfo.status, 401);
  assert.equal((await protectedClientCompanyInfo.json()).code, 'UNAUTHORIZED');

  const invalidClientRegistration = await fetch(
    `${base}/api/v1/auth/client-register`,
    {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({})
    }
  );
  assert.equal(invalidClientRegistration.status, 400);
  assert.equal((await invalidClientRegistration.json()).code, 'VALIDATION_ERROR');

  const removedAadhaarRoute = await fetch(`${base}/api/v1/auth/register/aadhaar/send-otp`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({})
  });
  assert.equal(removedAadhaarRoute.status, 404);

  const missingReferralCode = await fetch(`${base}/api/v1/auth/register/complete`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ registrationToken: 'a'.repeat(20) })
  });
  assert.equal(missingReferralCode.status, 400);
  assert.equal((await missingReferralCode.json()).code, 'VALIDATION_ERROR');

  const registrationDocumentsWithoutToken = await fetch(
    `${base}/api/v1/auth/register/documents`,
  );
  assert.equal(registrationDocumentsWithoutToken.status, 401);
  assert.equal(
    (await registrationDocumentsWithoutToken.json()).code,
    'INVALID_REGISTRATION_TOKEN',
  );

  const registrationUploadWithoutToken = await fetch(
    `${base}/api/v1/auth/register/documents/signed_agreement`,
    { method: 'POST' },
  );
  assert.equal(registrationUploadWithoutToken.status, 401);
  assert.equal(
    (await registrationUploadWithoutToken.json()).code,
    'INVALID_REGISTRATION_TOKEN',
  );

  const incompleteRegistration = await fetch(`${base}/api/v1/auth/register/step1`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      fullName: 'Test Coordinator',
      mobile: '9876543210',
      email: 'test@example.com',
      city: 'Gurugram',
      operatingStates: ['Haryana'],
      password: 'valid-password'
    })
  });
  assert.equal(incompleteRegistration.status, 400);
  assert.equal((await incompleteRegistration.json()).code, 'VALIDATION_ERROR');
});
