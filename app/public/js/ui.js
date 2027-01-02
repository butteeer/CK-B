/**
 * Small pieces that every page uses: elements, labels, dialogs and short messages
 */
window.ckbUi = (function() {
    const LEVELS = ['Easy', 'Medium', 'Hard'];
    const CATEGORIES = ['CKA', 'CKAD', 'CKS', 'KCNA', 'KCSA', 'Linux', 'Networking', 'Security', 'Ansible', 'Terraform', 'Mixed'];
    
    // Create an element with a class and text. Texts of exams and questions always go
    // through textContent, never innerHTML, because anyone can write them.
    function el(tag, className, text) {
        const node = document.createElement(tag);
        if (className) node.className = className;
        if (text !== undefined) node.textContent = text;
        return node;
    }
    
    const count = (number, word) => `${number} ${word}${number === 1 ? '' : 's'}`;
    
    /** Minutes as a short text, like "1 h 30 min" */
    function formatMinutes(minutes) {
        const hours = Math.floor(minutes / 60);
        return [hours && `${hours} h`, (minutes % 60 || !hours) && `${minutes % 60} min`].filter(Boolean).join(' ');
    }
    
    /** Difficulty as bars and its name */
    function createLevel(difficulty) {
        const level = el('span', 'level');
        const bars = el('span', 'level-bars');
        bars.setAttribute('aria-hidden', 'true');
        LEVELS.forEach((_, index) => bars.append(el('i', index <= LEVELS.indexOf(difficulty) ? 'on' : '')));
        level.append(bars, difficulty);
        return level;
    }
    
    /** What to call the certification of an exam or question. "Other" doesn't say what it is about. */
    function categoryName({ category, topic = '', name = '', id = '' }) {
        if (category !== 'Other') return category;
        const text = `${topic} ${name} ${id}`.toLowerCase();
        return ['Docker', 'Helm'].find(tool => text.includes(tool.toLowerCase())) || category;
    }
    
    /** The certifications of exams or questions, in the order most people know them */
    function sortCategories(items) {
        const place = category => (CATEGORIES.includes(category) ? CATEGORIES.indexOf(category) : category === 'Other' ? 99 : 50);
        return [...new Set(items.map(item => item.category))].sort((a, b) => place(a) - place(b) || a.localeCompare(b));
    }
    
    /** The name of a whole category, like "Docker and Helm" for "Other" */
    function categoryTitle(category, items) {
        const names = [...new Set(items.filter(item => item.category === category).map(categoryName))];
        return names.length > 1 ? `${names.slice(0, -1).join(', ')} and ${names[names.length - 1]}` : names[0] || category;
    }
    
    function createCategory(item) {
        const tag = el('span', 'cat-tag', categoryName(item));
        tag.dataset.cat = item.category;
        return tag;
    }
    
    /**
     * Ask something in a dialog
     * @param {Object} options
     * @param {string} options.title
     * @param {string|Node} [options.text] - Every line of a string becomes a paragraph
     * @param {Array<Object>} options.choices - Buttons as { value, text, className, autofocus }
     * @returns {Promise<string>} The value of the button, or '' when the dialog was closed with Esc
     */
    function choose({ title, text = '', choices }) {
        const dialog = el('dialog', 'ckb-dialog');
        const heading = el('h2', '', title);
        heading.id = `dialog-title-${Date.now()}`;
        dialog.setAttribute('aria-labelledby', heading.id);
        const content = el('div', 'dialog-text');
        content.append(...(typeof text === 'string' ? text.split('\n').filter(Boolean).map(line => el('p', '', line)) : [text]));
        
        const form = el('form', 'dialog-actions');
        form.method = 'dialog';
        form.append(...choices.map(choice => {
            const button = el('button', `btn ${choice.className || 'btn-secondary'}`, choice.text);
            button.value = choice.value;
            button.autofocus = Boolean(choice.autofocus);
            return button;
        }));
        dialog.append(heading, content, form);
        
        document.body.append(dialog);
        dialog.showModal();
        return new Promise(resolve => {
            dialog.addEventListener('close', () => {
                dialog.remove();
                resolve(dialog.returnValue);
            });
        });
    }
    
    /**
     * Ask a question that has one action
     * @param {Object} options - title and text as above
     * @param {string} options.action - Text of the button that does it
     * @param {string|null} [options.cancel] - Text of the other button, null for a message with one button
     * @param {boolean} [options.danger] - Something is lost. The focus then starts on the other button.
     * @returns {Promise<boolean>} true when the action was chosen
     */
    async function ask({ title, text, action, cancel = 'Cancel', danger = false }) {
        const choices = [{ value: 'action', text: action, className: danger ? 'btn-danger' : 'btn-primary' }];
        if (cancel) choices.push({ value: '', text: cancel, autofocus: danger });
        return await choose({ title, text, choices }) === 'action';
    }
    
    /** Tell something that needs an answer like "OK" */
    const tell = ({ title, text, action = 'OK' }) => ask({ title, text, action, cancel: null });
    
    /** A short message at the bottom that goes away by itself */
    function notify(message) {
        document.querySelectorAll('.share-note').forEach(old => old.remove());
        const note = el('div', 'share-note');
        note.setAttribute('role', 'status');
        // An open dialog lies on top of everything outside it
        (document.querySelector('dialog[open]') || document.body).append(note);
        // Screen readers only read what is added to a status that is already there
        requestAnimationFrame(() => { note.textContent = message; });
        setTimeout(() => note.remove(), 4000);
    }
    
    /** @returns {Promise<boolean>} true when the text is on the clipboard */
    async function copy(text) {
        try {
            await navigator.clipboard.writeText(text);
            return true;
        } catch (error) {
            // The clipboard API needs HTTPS or localhost, so fall back to a selection.
            // It goes inside an open dialog because dialogs keep focus to themselves.
            const focused = document.activeElement;
            const area = el('textarea', 'copy-area');
            area.value = text;
            (document.querySelector('dialog[open], .modal.show') || document.body).append(area);
            area.select();
            const copied = document.execCommand('copy');
            area.remove();
            focused?.focus?.({ preventScroll: true });
            return copied;
        }
    }
    
    /** Give every block of code in the container a copy button. onCopy gets the copied text. */
    function addCopyButtons(container, onCopy = () => {}) {
        container.querySelectorAll('pre').forEach(pre => {
            const box = el('div', 'code-box');
            const button = el('button', 'copy-button', 'Copy');
            button.type = 'button';
            button.addEventListener('click', async () => {
                const text = pre.textContent;
                onCopy(text);
                notify(await copy(text) ? 'Copied, ready to paste' : 'Could not copy. Select the text and copy it yourself.');
            });
            // Long lines scroll sideways, also with the arrow keys
            pre.tabIndex = 0;
            pre.replaceWith(box);
            box.append(pre, button);
        });
    }
    
    // What the server does to set up an environment, and about how many seconds it takes
    const SETUP_STEPS = {
        desktop: { label: 'Reset the desktop', usual: 3 },
        cluster: { label: 'Start the Kubernetes cluster', usual: 20 },
        connect: { label: 'Connect to the cluster', usual: 4 },
        clean: { label: 'Clean up the cluster', usual: 8 },
        prepare: { label: 'Make the virtual machines', usual: 420 },
        machines: { label: 'Start the virtual machines', usual: 10 },
        question: { label: 'Prepare the question', usual: 4 },
        nodeQuestion: { label: 'Prepare the question', usual: 45 }, // Kubernetes needs its time to notice a broken node
        questions: { label: 'Prepare the questions', usual: 60 }
    };
    
    function findStep({ steps }, { name }) {
        const has = other => steps.some(step => step.name === other);
        if (name !== 'question' || has('clean')) return SETUP_STEPS[name];
        // Only practice cleans the cluster, an exam has more than one question
        return SETUP_STEPS[has('machines') ? 'nodeQuestion' : 'questions'];
    }
    const setupLabel = setup => findStep(setup, setup.steps[setup.current]).label;
    
    /** Show the steps of a setup in a list. The setup comes with the status of the session. */
    function showSetup(list, setup) {
        list.hidden = !setup;
        if (!setup) return;
        const { steps, current, done, total } = setup;
        list.replaceChildren(...steps.map((step, index) => {
            const isDone = index < current;
            const isCurrent = index === current;
            const item = el('li', isDone ? 'is-done' : isCurrent ? 'is-current' : '');
            if (isCurrent) item.setAttribute('aria-current', 'step');
            const mark = el('span', 'setup-mark', isDone ? '\u2713' : '');
            mark.setAttribute('aria-hidden', 'true');
            item.append(mark, el('span', 'setup-label', findStep(setup, step).label));
            if (isDone) item.append(el('span', 'visually-hidden', ', done'));
            if (isCurrent && total) item.append(el('span', 'setup-note', `${done + 1} of ${total}`));
            else if (step.seconds) item.append(el('span', 'setup-note', `${step.seconds} s`));
            return item;
        }));
    }
    
    /** @returns {number} How much of a setup is done, from 0 to 1. It keeps moving, but is never full. */
    function setupShare(setup) {
        const { steps, current, done, total } = setup;
        const usual = steps.map(step => findStep(setup, step).usual);
        const sum = seconds => seconds.reduce((all, one) => all + one, 0);
        const part = total ? done / total : 0.95 * (1 - Math.exp(-(steps[current].seconds || 0) / usual[current]));
        return (sum(usual.slice(0, current)) + part * usual[current]) / sum(usual);
    }
    
    // Solving needs a keyboard and room for the terminal beside the question
    const isPhone = () => window.matchMedia('(max-width: 760px)').matches && window.matchMedia('(pointer: coarse)').matches;
    
    return { LEVELS, el, count, formatMinutes, createLevel, sortCategories, categoryName, categoryTitle, createCategory, choose, ask, tell, notify, copy, addCopyButtons, setupLabel, showSetup, setupShare, isPhone };
})();
