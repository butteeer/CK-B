const dailyService = require('../services/dailyService');
const logger = require('../utils/logger');

/** Today's challenge, the earlier ones, and the days the logged-in user completed */
async function getDaily(req, res) {
  try {
    return res.json(await dailyService.getDaily(req.user));
  } catch (error) {
    logger.error('Error getting the daily challenge', { error: error.message });
    return res.status(500).json({ error: 'Failed to get the daily challenge', message: error.message });
  }
}

module.exports = {
  getDaily
};
