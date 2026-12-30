/**
 * Remote Desktop Service
 * Handles remote desktop connection and management
 */
import { getVncInfo } from './exam-api.js';

const RETRY_MS = 5000;

let attempt = 0;

/**
 * Open the remote desktop in the frame. Tries again until it works.
 * @param {HTMLIFrameElement} vncFrame
 * @param {Function} showStatus - Gets a message and "info", "success" or "error"
 */
async function connectToRemoteDesktop(vncFrame, showStatus) {
    attempt += 1;
    const current = attempt;
    showStatus('Connecting to the desktop...', 'info');
    while (current === attempt) {
        try {
            const { defaultPassword } = await getVncInfo();
            vncFrame.addEventListener('load', () => showStatus('Desktop loaded', 'success'), { once: true });
            vncFrame.src = `/vnc-proxy/?autoconnect=true&resize=scale&show_dot=true&reconnect=true&password=${encodeURIComponent(defaultPassword)}`;
            return;
        } catch (error) {
            console.error('Error connecting to the remote desktop:', error);
            showStatus('The desktop can\'t be reached. Trying again...', 'error');
            await new Promise(resolve => setTimeout(resolve, RETRY_MS));
        }
    }
}

export { connectToRemoteDesktop };
