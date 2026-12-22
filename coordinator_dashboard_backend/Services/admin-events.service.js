const Coordinator = require('../Models/coordinator.model');
const Client = require('../Models/client.model');
const User = require('../Models/user.model');
const ShareRequest = require('../Models/share-request.model');

const subscribers = new Set();
let streams = [];

function isReferralRequest(value) {
  return value && ['pending_referral', 'referral_sent'].includes(value.status);
}

function isClientReferralRequest(value) {
  return value
    && !value.coordinator
    && ['pending_referral', 'referral_sent'].includes(value.referralStatus);
}

function changedFields(change) {
  const updated = Object.keys(change.updateDescription?.updatedFields || {});
  const removed = change.updateDescription?.removedFields || [];
  return new Set([...updated, ...removed]);
}

function classifyChange(modelName, change) {
  if (modelName === 'ShareRequest') return 'shares';

  const operation = change.operationType;
  if (modelName === 'User') {
    if (operation !== 'update' || !changedFields(change).has('status')) return null;
    if (change.fullDocument?.role === 'coordinator') return 'coordinators';
    if (change.fullDocument?.role === 'client') return 'clients';
    return null;
  }
  if (operation === 'delete') {
    return modelName === 'Coordinator'
      ? ['referrals', 'coordinators']
      : ['referrals', 'clients'];
  }
  if (operation === 'insert' || operation === 'replace') {
    const request = modelName === 'Coordinator'
      ? isReferralRequest(change.fullDocument)
      : isClientReferralRequest(change.fullDocument);
    return request ? 'referrals' : null;
  }
  if (operation !== 'update') return null;

  const fields = changedFields(change);
  if (modelName === 'Coordinator') {
    return isReferralRequest(change.fullDocument) || fields.has('status')
      ? 'referrals'
      : null;
  }
  if (modelName === 'Client') {
    if (fields.has('coordinator')) return ['referrals', 'clients'];
    return isClientReferralRequest(change.fullDocument) || fields.has('referralStatus')
      ? 'referrals'
      : null;
  }
  return null;
}

function publish(event) {
  for (const subscriber of subscribers) {
    try {
      subscriber(event);
    } catch (error) {
      console.error('Admin change subscriber failed', error.message);
    }
  }
}

function closeStreams() {
  const activeStreams = streams;
  streams = [];
  for (const stream of activeStreams) {
    stream.close().catch((error) => {
      console.error('Could not close admin change stream', error.message);
    });
  }
}

function startStreams() {
  const watchedModels = [
    ['Coordinator', Coordinator],
    ['Client', Client],
    ['User', User],
    ['ShareRequest', ShareRequest]
  ];
  const openedStreams = [];
  try {
    for (const [modelName, model] of watchedModels) {
      const stream = model.watch([], { fullDocument: 'updateLookup' });
      openedStreams.push(stream);
      stream.on('change', (change) => {
        const classified = classifyChange(modelName, change);
        if (classified) {
          publish({
            type: 'change',
            resources: Array.isArray(classified) ? classified : [classified]
          });
        }
      });
      stream.on('error', (error) => {
        console.error(`MongoDB ${modelName} change stream failed`, error.message);
        publish({ type: 'error' });
      });
    }
    streams = openedStreams;
  } catch (error) {
    streams = openedStreams;
    console.error('Could not start admin change streams', error.message);
    closeStreams();
    publish({ type: 'error' });
  }
}

function subscribe(subscriber) {
  subscribers.add(subscriber);
  if (subscribers.size === 1) startStreams();

  return () => {
    subscribers.delete(subscriber);
    if (subscribers.size === 0) closeStreams();
  };
}

module.exports = { subscribe, classifyChange };
