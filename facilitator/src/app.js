const { STATUS_CODES } = require('http');
const express = require('express');
const morgan = require('morgan');
const helmet = require('helmet');
const cors = require('cors');
const config = require('./config');
const logger = require('./utils/logger');
const redisClient = require('./utils/redisClient');

// Import routes
const sshRoutes = require('./routes/sshRoutes');
const examRoutes = require('./routes/examRoutes');
const assessmentRoutes = require('./routes/assessmentRoutes');
const remoteDesktopRoutes = require('./routes/remoteDesktopRoutes');
const practiceRoutes = require('./routes/practiceRoutes');
const accountRoutes = require('./routes/accountRoutes');
const dailyRoutes = require('./routes/dailyRoutes');
const { loadUser } = require('./middleware/session');
const examService = require('./services/examService');

// Initialize Express app
const app = express();

// Apply middleware
app.use(helmet()); // Security headers
app.use(cors()); // Enable CORS for all routes
app.use('/api/v1/account/import', express.json({ limit: '1mb' })); // A long history needs more than the default
app.use(express.json()); // Parse JSON request bodies
app.use(express.urlencoded({ extended: true })); // Parse URL-encoded request bodies

// HTTP request logging
app.use(morgan('combined', { 
  stream: { 
    write: message => logger.http(message.trim()) 
  } 
}));

// Sets req.user when someone is logged in
app.use('/api/v1', loadUser);

// API routes
app.use('/api/v1', sshRoutes);
app.use('/api/v1/exams', examRoutes);
app.use('/api/v1/assements', assessmentRoutes);
app.use('/api/v1/remote-desktop', remoteDesktopRoutes);
app.use('/api/v1/practice', practiceRoutes);
app.use('/api/v1/account', accountRoutes);
app.use('/api/v1/daily', dailyRoutes);

// Root route
app.get('/', (req, res) => {
  res.json({
    message: 'Facilitator Service API',
    version: '1.0.0'
  });
});

// 404 Handler
app.use((req, res) => {
  logger.warn(`Route not found: ${req.method} ${req.originalUrl}`);
  res.status(404).json({
    error: 'Not Found',
    message: `The requested resource ${req.originalUrl} was not found`
  });
});

// Error handler
app.use((err, req, res, next) => {
  // The request itself is the problem, for example broken JSON or a body that is too large
  if (err.status >= 400 && err.status < 500) {
    logger.warn('Request could not be read', { error: err.message });
    return res.status(err.status).json({
      error: STATUS_CODES[err.status],
      message: err.status === 413 ? 'The request is too large.' : 'The request could not be read.'
    });
  }
  logger.error('Unhandled error', { error: err.message, stack: err.stack });
  res.status(500).json({
    error: 'Internal Server Error',
    message: config.env === 'development' ? err.message : 'An unexpected error occurred'
  });
});

// Initialize Redis connection
(async () => {
  try {
    await redisClient.connect();
    logger.info('Redis connected successfully');
  } catch (error) {
    logger.error(`Redis connection failed: ${error.message}`);
    return;
  }
  try {
    await examService.failInterruptedSession();
  } catch (error) {
    logger.error('Error checking for an interrupted session', { error: error.message });
  }
})();

// Start the server
const PORT = config.port;
app.listen(PORT, () => {
  logger.info(`Server running in ${config.env} mode on port ${PORT}`);
});

module.exports = app; // Export for testing 