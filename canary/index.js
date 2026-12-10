const synthetics = require('Synthetics');
const log = require('SyntheticsLogger');

const target = new URL(process.env.TARGET_URL);

async function healthCheck() {
  const requestOptions = {
    hostname: target.hostname,
    path: target.pathname,
    protocol: 'https:',
    method: 'GET',
    port: 443,
  };

  await synthetics.executeHttpStep('GET ' + target.pathname, requestOptions, (res) => {
    if (res.statusCode !== 200) {
      throw new Error('Health check devolvio HTTP ' + res.statusCode);
    }
  });
}

exports.handler = async () => {
  log.info('Sondeando ' + process.env.TARGET_URL);
  await synthetics.executeStep('health', healthCheck);
};
