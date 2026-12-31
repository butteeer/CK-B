const { Client } = require('ssh2');
const fs = require('fs');
const logger = require('../utils/logger');
const config = require('../config');

/**
 * Execute a command on a remote SSH server
 * @param {string} command - The command to execute
 * @param {Object} [target] - Connection settings, the jumphost by default
 * @param {Function} [onOutput] - Gets every part of the output as soon as it arrives
 * @returns {Promise<Object>} The result of the command execution
 */
async function executeCommand(command, target = config.ssh, onOutput = () => {}) {
  logger.info(`Executing command: ${command}`);
  
  return new Promise((resolve, reject) => {
    const conn = new Client();
    let stdout = '';
    let stderr = '';
    
    conn.on('ready', () => {
      logger.info('SSH connection established');
      
      conn.exec(command, (err, stream) => {
        if (err) {
          logger.error('Failed to execute command', { error: err.message });
          conn.end();
          return reject(err);
        }
        
        stream.on('data', (data) => {
          stdout += data.toString();
          onOutput(data.toString());
        });
        
        stream.stderr.on('data', (data) => {
          stderr += data.toString();
        });
        
        // A command that was killed has a signal instead of an exit code
        stream.on('close', (code, signal) => {
          conn.end();
          if (typeof code !== 'number' && !signal) {
            logger.error('The connection was lost while a command was running');
            return reject(new Error('The connection was lost before the command finished'));
          }
          logger.info(`Command execution completed with exit code: ${code ?? signal}`);
          resolve({
            exitCode: code,
            stdout,
            stderr
          });
        });
      });
    });
    
    conn.on('error', (err) => {
      logger.error('SSH connection error', { error: err.message });
      reject(err);
    });
    
    // Configure connection for jumphost which accepts passwordless authentication
    const connectionConfig = {
      host: target.host,
      port: target.port,
      username: target.username,
      // For passwordless authentication
      readyTimeout: 30000, // Increase timeout for slow connections
    };
    
    // Add authentication methods if available
    if (target.privateKeyPath) {
      logger.info('Using private key authentication');
      try {
        connectionConfig.privateKey = fs.readFileSync(target.privateKeyPath);
      } catch (err) {
        logger.error('Failed to read private key', { error: err.message });
        return reject(new Error(`Failed to read private key: ${err.message}`));
      }
    } else if (target.password) {
      logger.info('Using password authentication');
      connectionConfig.password = target.password;
    } else {
      logger.info('Using passwordless authentication');
      // In production environment, this typically uses SSH agent forwarding
      // or hostbased authentication which is configured in SSH config
    }
    
    conn.connect(connectionConfig);
  });
}

module.exports = {
  executeCommand
}; 