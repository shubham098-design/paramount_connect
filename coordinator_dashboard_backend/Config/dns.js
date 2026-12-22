const dns = require('node:dns');

function configureDns(servers) {
  if (servers.length > 0) dns.setServers(servers);
}

module.exports = { configureDns };
