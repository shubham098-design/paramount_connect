const { REQUIRED_DOCUMENTS } = require('../Config/constants');

function getRequiredDocuments(settings) {
  return settings?.requiredDocuments?.length
    ? settings.requiredDocuments
    : REQUIRED_DOCUMENTS;
}

module.exports = { getRequiredDocuments };
