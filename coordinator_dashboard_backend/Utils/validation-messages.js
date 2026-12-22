const fieldLabels = {
  businessName: 'Business name',
  callDueAt: 'Call due date',
  city: 'City',
  communicationAddress: 'Communication address',
  confirmPassword: 'Password confirmation',
  contacts: 'Contacts',
  dateOfBirth: 'Date of birth',
  email: 'Email address',
  emergencyContactNumber: 'Emergency contact number',
  fatherName: "Father's name",
  file: 'File',
  fullName: 'Full name',
  gender: 'Gender',
  identifier: 'Email or mobile number',
  items: 'Requested information',
  latitude: 'Latitude',
  longitude: 'Longitude',
  mobile: 'Mobile number',
  name: 'Name',
  operatingStates: 'Operating states',
  password: 'Password',
  permanentAddress: 'Permanent address',
  proposalLocation: 'Proposal location',
  referralCode: 'Referral code',
};

function fieldLabel(path) {
  const segments = Array.isArray(path) ? path : String(path || '').split('.');
  const field = segments.filter((part) => !/^\d+$/.test(String(part))).pop();
  if (!field) return 'This field';
  if (fieldLabels[field]) return fieldLabels[field];
  return String(field)
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .replace(/[_-]/g, ' ')
    .replace(/^./, (character) => character.toUpperCase());
}

function validationIssueMessage(issue) {
  const label = fieldLabel(issue.path);
  const lowerLabel = label.toLowerCase();

  if (issue.code === 'unrecognized_keys') {
    return 'Remove unsupported information and try again.';
  }
  if (issue.code === 'invalid_type') {
    return issue.input === undefined || issue.input === null
      ? `${label} is required.`
      : `Enter a valid ${lowerLabel}.`;
  }
  if (issue.code === 'too_small') {
    if (issue.origin === 'string' && issue.minimum === 1) {
      return `${label} is required.`;
    }
    if (issue.origin === 'string') {
      return `${label} must be at least ${issue.minimum} characters.`;
    }
    if (issue.origin === 'array') {
      return `Select at least ${issue.minimum} ${lowerLabel}.`;
    }
    if (issue.origin === 'number') {
      return `${label} must be greater than ${issue.minimum}.`;
    }
  }
  if (issue.code === 'too_big') {
    if (issue.origin === 'string') {
      return `${label} must be no more than ${issue.maximum} characters.`;
    }
    if (issue.origin === 'array') {
      return `Select no more than ${issue.maximum} ${lowerLabel}.`;
    }
  }
  if (issue.code === 'invalid_format') {
    return issue.format === 'email'
      ? 'Enter a valid email address.'
      : `Enter a valid ${lowerLabel}.`;
  }
  if (issue.code === 'invalid_value') {
    return `Choose a valid ${lowerLabel}.`;
  }
  return `Check ${lowerLabel} and try again.`;
}

function mongooseValidationMessage(error) {
  const label = fieldLabel(error.path);
  const lowerLabel = label.toLowerCase();
  if (error.kind === 'required') return `${label} is required.`;
  if (error.kind === 'enum') return `Choose a valid ${lowerLabel}.`;
  if (error.kind === 'minlength') return `${label} is too short.`;
  if (error.kind === 'maxlength') return `${label} is too long.`;
  return `Enter a valid ${lowerLabel}.`;
}

module.exports = { fieldLabel, validationIssueMessage, mongooseValidationMessage };
