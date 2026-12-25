/**
 * Share helper: uses the device's share sheet when there is one,
 * otherwise copies the text to the clipboard.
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

    const content = [text, url].filter(Boolean).join('\n');
    let copied = false;
    try {
        await navigator.clipboard.writeText(content);
        copied = true;
    } catch (error) {
        // The clipboard API needs HTTPS or localhost, so fall back to a selection.
        // It goes inside an open dialog because dialogs keep focus to themselves.
        const area = document.createElement('textarea');
        area.value = content;
        (document.querySelector('.modal.show') || document.body).appendChild(area);
        area.select();
        copied = document.execCommand('copy');
        area.remove();
    }

    const note = document.createElement('div');
    note.className = 'share-note';
    note.setAttribute('role', 'status');
    note.textContent = copied ? 'Copied, ready to paste' : 'Could not copy. Copy the page address instead.';
    document.body.appendChild(note);
    setTimeout(() => note.remove(), 3000);
};
