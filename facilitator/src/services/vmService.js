/**
 * VM Service
 * Some questions need real nodes. They run on three virtual machines in the container
 * vm-cluster, and only for people who chose virtual machines.
 */

const config = require('../config');
const logger = require('../utils/logger');

const LOCKED = {
  success: false,
  error: 'Locked',
  message: 'This question needs virtual machines. Choose them on the Practice page to open it.'
};

/** @returns {boolean} true when the question cannot be opened with this choice ("vm" or "containers") */
const isLocked = (summary, environment) => summary.needs === 'vm' && environment !== 'vm';

/**
 * Find out if virtual machines can run on this computer
 * @returns {Promise<Object>} { available, reason, message, prepared, ... }, see status() in vm-cluster/vmctl.py.
 *   "reason" is processor, virtualization, memory, disk or service, and "message" says it to the user.
 *   "prepared" tells which states of the machines are saved already. The others take some minutes at
 *   their first start.
 */
async function getStatus() {
  try {
    const response = await fetch(`${config.vmCluster.url}/status`, { signal: AbortSignal.timeout(4000) });
    if (!response.ok) throw new Error(`Status ${response.status}`);
    return await response.json();
  } catch (error) {
    // Normal when CK-B was started without this service
    logger.warn('No answer from the virtual machines', { error: error.message });
    return { available: false, reason: 'service', message: 'The virtual machines of CK-B are not running on this computer.', prepared: {} };
  }
}

/**
 * Find out why a question cannot start, before anything is started or deleted for it
 * @param {Object} entry - Question from questionService.findQuestion
 * @param {boolean} [freesMemory] - Another cluster is deleted first, so nobody knows yet if the memory is enough
 * @returns {Promise<Object|null>} Result object with the problem, or null
 */
async function findProblem(entry, freesMemory = false) {
  if (!entry.machines) return null;
  const { available, reason, message } = await getStatus();
  if (available || (freesMemory && reason === 'memory')) return null;
  return { success: false, error: 'Unavailable', message };
}

module.exports = { LOCKED, isLocked, getStatus, findProblem };
