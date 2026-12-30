/**
 * Share helper: uses the device's share sheet when there is one,
 * otherwise copies the text to the clipboard. Needs ui.js.
 */
window.ckbShare = async function ({ title, text, url }) {
    if (navigator.share) {
        try {
            await navigator.share({ title, text, url });
            return;
        } catch (error) {
            if (error.name === 'AbortError') return; // The user closed the share sheet
        }
    }

    const copied = await window.ckbUi.copy([text, url].filter(Boolean).join('\n'));
    window.ckbUi.notify(copied ? 'Copied, ready to paste' : 'Could not copy. Copy the page address instead.');
};
