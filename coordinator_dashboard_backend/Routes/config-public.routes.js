const router = require('express').Router();
const Settings = require('../Models/settings.model');
const asyncHandler = require('../Utils/asyncHandler');
const { success } = require('../Utils/response');
const { STATES, PROPOSAL_LOCATIONS } = require('../Config/constants');

router.get('/options', asyncHandler(async (_req, res) => {
  const settings = await Settings.findOne({ key: 'main' });
  return success(res, 'Configuration options', {
    allowedStates: settings?.allowedStates || STATES,
    proposalLocations: PROPOSAL_LOCATIONS,
    maxOperatingStates: settings?.maxOperatingStates || 4
  });
}));

module.exports = router;
