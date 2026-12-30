/**
 * The divider between the question and the environment: drag it, or use the arrow keys.
 * The width is saved as a share of the page, so that it also fits another screen.
 */
window.ckbPanels = (function() {
    const STORAGE_KEY = 'examPanelWidth';
    const DEFAULT = 36;
    const MIN = 22;
    const MAX = 65;
    
    const divider = document.getElementById('panelDivider');
    const panel = document.getElementById('questionPanel');
    const container = document.getElementById('mainContainer');
    let width = DEFAULT;
    
    function show(percent) {
        width = Math.min(MAX, Math.max(MIN, percent));
        panel.style.width = `${width}%`;
        divider.setAttribute('aria-valuenow', Math.round(width));
    }
    
    function save() {
        try {
            localStorage.setItem(STORAGE_KEY, `${width}%`);
        } catch (error) {
            // Storage can be turned off. The width then only lasts until the page is closed.
        }
    }
    
    function restore() {
        let saved = '';
        try {
            saved = localStorage.getItem(STORAGE_KEY) || '';
        } catch (error) {
            // See above
        }
        const number = parseFloat(saved);
        // Older versions saved pixels
        const percent = saved.endsWith('px') ? (number / container.offsetWidth) * 100 : number;
        show(percent > 0 ? percent : DEFAULT);
    }
    
    function reset() {
        show(DEFAULT);
        save();
    }
    
    divider.setAttribute('aria-valuemin', MIN);
    divider.setAttribute('aria-valuemax', MAX);
    
    divider.addEventListener('pointerdown', event => {
        event.preventDefault();
        divider.focus();
        divider.setPointerCapture(event.pointerId);
        // The desktop is a page of its own and would swallow the mouse
        document.body.classList.add('is-resizing');
        // The divider is wider than a line, so keep the distance to where it was grabbed
        const offset = event.clientX - panel.getBoundingClientRect().width;
        const move = moved => show(((moved.clientX - offset) / container.offsetWidth) * 100);
        const stop = () => {
            document.body.classList.remove('is-resizing');
            divider.removeEventListener('pointermove', move);
            save();
        };
        divider.addEventListener('pointermove', move);
        divider.addEventListener('lostpointercapture', stop, { once: true });
    });
    divider.addEventListener('dblclick', reset);
    divider.addEventListener('keydown', event => {
        const steps = { ArrowLeft: width - 2, ArrowRight: width + 2, Home: MIN, End: MAX };
        if (!(event.key in steps) || event.ctrlKey) return;
        event.preventDefault();
        show(steps[event.key]);
        save();
    });
    
    restore();
    return { reset };
})();
