const redisClient = require('../utils/redisClient');

const sendUnavailable = res => res.status(503).json({
  error: 'Service Unavailable',
  message: 'CK-B can\'t reach its database right now. Please try again in a moment.'
});

/**
 * Answer with an error when the database is down. Without this, the request would wait
 * until the database is back, and the page would load forever.
 */
async function requireDatabase(req, res, next) {
  if (await redisClient.isAvailable()) return next();
  return sendUnavailable(res);
}

module.exports = { requireDatabase, sendUnavailable };
