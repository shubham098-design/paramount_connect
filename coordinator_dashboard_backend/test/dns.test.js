const assert = require('node:assert/strict');
const dns = require('node:dns');
const test = require('node:test');
const { configureDns } = require('../Config/dns');

test('configureDns applies the configured resolver list', (t) => {
  const originalSetServers = dns.setServers;
  let configuredServers;
  dns.setServers = (servers) => {
    configuredServers = servers;
  };
  t.after(() => {
    dns.setServers = originalSetServers;
  });

  configureDns(['8.8.8.8', '1.1.1.1']);

  assert.deepEqual(configuredServers, ['8.8.8.8', '1.1.1.1']);
});

test('configureDns leaves the system resolver unchanged when unset', (t) => {
  const originalSetServers = dns.setServers;
  dns.setServers = () => {
    assert.fail('setServers should not be called without configured resolvers');
  };
  t.after(() => {
    dns.setServers = originalSetServers;
  });

  configureDns([]);
});
