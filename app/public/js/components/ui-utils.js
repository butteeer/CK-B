/**
 * UI Utilities
 * Full screen, notices and the status of a connection
 */

const { el } = window.ckbUi;

const STATUS_MS = 2500;

/** Show the status of a connection over its panel. A success goes away by itself. */
function showConnectionStatus(element, message, type = 'info') {
    element.textContent = message;
    element.dataset.type = type;
    element.classList.add('show');
    clearTimeout(element.hideTimer);
    if (type === 'success') element.hideTimer = setTimeout(() => element.classList.remove('show'), STATUS_MS);
}

const isFullscreen = () => Boolean(document.fullscreenElement || document.webkitFullscreenElement);

async function requestFullscreen(element) {
    try {
        await (element.requestFullscreen || element.webkitRequestFullscreen).call(element);
        // Esc belongs to vim here, not to the browser. Holding it still leaves full screen.
        await navigator.keyboard?.lock?.(['Escape']);
    } catch (error) {
        // Some browsers and devices don't allow it. Everything works without it.
        console.warn('Full screen is not available:', error.message);
    }
}

function exitFullscreen() {
    (document.exitFullscreen || document.webkitExitFullscreen).call(document);
}

/**
 * Show a notice below the header
 * @param {string} message
 * @param {Object} [options]
 * @param {boolean} [options.isUrgent]
 * @param {number} [options.delay] - Milliseconds until it goes away
 */
function showToast(message, { isUrgent = false, delay = 8000 } = {}) {
    const toast = el('div', `notice${isUrgent ? ' is-urgent' : ''}`);
    const close = el('button', 'notice-close', '×');
    close.type = 'button';
    close.setAttribute('aria-label', 'Close this message');
    close.addEventListener('click', () => toast.remove());
    toast.append(el('p', '', message), close);
    document.getElementById('toastStack').append(toast);
    setTimeout(() => toast.remove(), delay);
}

export { showConnectionStatus, isFullscreen, requestFullscreen, exitFullscreen, showToast };
