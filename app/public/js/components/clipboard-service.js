/**
 * Clipboard Service
 * Copies names and code from the question to this computer and to the remote desktop
 */

const { copy, notify } = window.ckbUi;

/** Put text on the clipboard of the remote desktop. It is extra, so nobody waits for it. */
function copyToRemoteDesktop(content) {
    fetch('/facilitator/api/v1/remote-desktop/clipboard', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ content })
    }).catch(error => console.error('Error copying to the remote desktop:', error));
}

async function copyCode(node) {
    const text = node.textContent;
    copyToRemoteDesktop(text);
    if (await copy(text)) {
        node.classList.add('is-copied');
        setTimeout(() => node.classList.remove('is-copied'), 1200);
        notify(`Copied: ${text.length > 40 ? `${text.slice(0, 40)}...` : text}`);
    } else {
        notify('Could not copy. Select the text and copy it yourself.');
    }
}

/** Make every piece of code in the text copy itself with a click, Enter or space */
function setupCodeCopy(container) {
    container.addEventListener('click', event => {
        const node = event.target.closest('.inline-code');
        // Someone who selects a part of it wants that part
        if (node && window.getSelection().isCollapsed) copyCode(node);
    });
    container.addEventListener('keydown', event => {
        if (!event.target.matches('.inline-code') || !['Enter', ' '].includes(event.key)) return;
        event.preventDefault();
        copyCode(event.target);
    });
}

export { copyToRemoteDesktop, setupCodeCopy };
