/**
 * Terminal Service
 * The terminal in the browser, connected to the environment over SSH
 */

const RETRY_MS = 2000;

let terminal = null;
let fitAddon = null;
let socket = null;

/**
 * Open the terminal and connect it. Must be called while its container is visible,
 * because the terminal measures it.
 * @param {HTMLElement} container
 * @param {Object} options
 * @param {Function} options.showStatus - Gets a message and "info", "success" or "error"
 * @param {Function} options.onLeave - Called for the keys that leave the terminal
 */
function openTerminal(container, { showStatus, onLeave }) {
    terminal = new Terminal({
        fontFamily: "'JetBrains Mono', ui-monospace, Menlo, Consolas, monospace",
        fontSize: container.clientWidth < 600 ? 13 : 16,
        lineHeight: 1.2,
        theme: {
            background: '#1E1E1E',
            foreground: '#F8F8F8',
            cursor: '#A0A0A0',
            selectionBackground: '#4a5578'
        },
        cursorBlink: !window.matchMedia('(prefers-reduced-motion: reduce)').matches,
        scrollback: 10000
    });
    fitAddon = new FitAddon.FitAddon();
    terminal.loadAddon(fitAddon);
    
    // The terminal keeps the Tab key for itself, so the keyboard needs another way out
    terminal.attachCustomKeyEventHandler(event => {
        const isLeaving = event.ctrlKey && event.shiftKey && event.key === 'ArrowLeft';
        if (isLeaving && event.type === 'keydown') {
            event.preventDefault();
            onLeave();
        }
        return !isLeaving;
    });
    
    terminal.open(container);
    fitAddon.fit();
    // Follows the window, the divider and switching between the views
    new ResizeObserver(fit).observe(container);
    connect(showStatus);
}

function fit() {
    if (!terminal?.element?.offsetParent) return; // Hidden, nothing to measure
    fitAddon.fit();
    sendSize();
}

function sendSize() {
    if (socket?.connected) socket.emit('resize', { cols: terminal.cols, rows: terminal.rows });
}

function connect(showStatus) {
    showStatus('Connecting to the terminal...', 'info');
    socket = io('/ssh', {
        forceNew: true,
        reconnectionAttempts: 1000,
        timeout: 1000,
        transports: ['polling'] // force polling for now to avoid invalid frame error , TODO: fix this
    });
    
    socket.on('connect', () => {
        showStatus('Terminal connected', 'success');
        sendSize();
    });
    socket.on('disconnect', () => {
        showStatus('The terminal lost its connection. Connecting again...', 'error');
        terminal.writeln('\r\n\x1b[1;31mConnection lost.\x1b[0m Connecting again...\r\n');
        setTimeout(() => { if (!socket.connected) socket.connect(); }, RETRY_MS);
    });
    socket.on('connect_error', () => showStatus('The terminal can\'t be reached. Trying again...', 'error'));
    socket.on('data', data => terminal.write(data));
    terminal.onData(data => {
        if (socket.connected) socket.emit('data', data);
        else socket.connect();
    });
}

const isOpen = () => terminal !== null;
const focusTerminal = () => terminal?.focus();

export { openTerminal, isOpen, focusTerminal };
