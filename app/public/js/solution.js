/**
 * Shows the written solution of a question, on every page that has one.
 *
 * A solution starts with its idea, then come steps that open one by one, so that someone who
 * is stuck can take only the push they need. A text without this structure is shown as it is.
 */
window.ckbSolution = (function() {
    const { el, count, copy, notify } = window.ckbUi;
    const CHECK = 'check your work';
    const NOTE = 'good to know';
    const LAST = ', last copied';
    // What a block of code is for. Text to read has no copy button.
    const KINDS = {
        bash: { label: 'Terminal', canCopy: true },
        yaml: { label: 'YAML', canCopy: true },
        output: { label: 'Output' },
        other: { label: 'Code', canCopy: true }
    };
    const SAME = { sh: 'bash', shell: 'bash', console: 'bash', yml: 'yaml', text: 'output' };
    
    // --- Code ---
    
    const BASH = /("(?:\\.|[^"\\])*"|'[^']*')|((?:^|\s)#.*)|(\s--?[A-Za-z][\w-]*)/g;
    const YAML = /("(?:\\.|[^"\\])*"|'[^']*')|((?:^|\s)#.*)|(^[\w./-]+:(?=\s|$))/g;
    const COLOURS = ['', 'code-string', 'code-comment', 'code-name'];
    
    // A browser breaks a line after a hyphen or slash too, which tears options and paths apart
    function appendWords(parent, text, className) {
        text.split(/(\s+)/).forEach(word => {
            const isKept = /[-/]/.test(word) && word.length <= 24;
            if (!className && !isKept) parent.append(word);
            else if (word) parent.append(el('span', [className, isKept && 'code-word'].filter(Boolean).join(' '), word));
        });
    }
    
    function appendColoured(parent, text, pattern) {
        let end = 0;
        for (const match of text.matchAll(pattern)) {
            appendWords(parent, text.slice(end, match.index), '');
            // A short option stays on one line with its value, like -n dev
            const value = pattern === BASH && match[3] && text.slice(match.index + match[0].length).match(/^ [\w./-]{1,20}(?=\s|$)/);
            if (value && match[0].length === 3) {
                const pair = el('span', 'code-word');
                pair.append(el('span', COLOURS[3], match[0].slice(1)), value[0]);
                parent.append(match[0][0], pair);
                end = match.index + match[0].length + value[0].length;
                continue;
            }
            appendWords(parent, match[0], COLOURS[[1, 2, 3].find(group => match[group] !== undefined)]);
            end = match.index + match[0].length;
        }
        appendWords(parent, text.slice(end), '');
    }
    
    /** Fill the element with the code, one element per line. Its text stays exactly the same. */
    function appendCode(parent, text, kind) {
        const lines = text.split('\n');
        let fileEnd = ''; // Set inside a file that is written with <<EOF
        let isYaml = kind === 'yaml';
        lines.forEach((line, index) => {
            const row = el('span', 'code-line');
            const start = line.match(isYaml ? /^\s*(?:- +)*/ : /^\s*/)[0];
            // A long line goes on below its own beginning
            row.style.setProperty('--indent', start.length + 2);
            row.append(start);
            if (fileEnd && line.trim() === fileEnd) {
                fileEnd = '';
                isYaml = false;
            }
            if (isYaml) appendColoured(row, line.slice(start.length), YAML);
            else if (kind === 'bash' && !fileEnd) appendColoured(row, line.slice(start.length), BASH);
            else row.append(line.slice(start.length));
            if (index < lines.length - 1) row.append('\n');
            parent.append(row);
            
            const file = kind === 'bash' && !fileEnd && line.match(/<<-?\s*(["']?)(\w+)\1/);
            if (file) {
                fileEnd = file[2];
                isYaml = /^[\w./-]+:(\s|$)/.test(lines[index + 1] || '');
            }
        });
    }
    
    function createCode(pre, onCopy) {
        const text = pre.textContent;
        const language = (pre.dataset.language || '').toLowerCase();
        const kind = KINDS[SAME[language] || language] ? SAME[language] || language : 'other';
        const { label, canCopy } = KINDS[kind];
        const block = el('div', `solution-code is-${kind}`);
        const bar = el('div', 'code-bar');
        bar.append(el('span', 'code-label', label));
        const code = el('code');
        appendCode(code, text, kind);
        const box = el('pre');
        box.append(code);
        // Its columns only make sense unbroken, so it scrolls sideways, also with the arrow keys
        if (!canCopy) box.tabIndex = 0;
        if (canCopy) {
            const button = el('button', 'copy-button', 'Copy');
            button.type = 'button';
            button.addEventListener('click', () => onCopy(text, block));
            bar.append(button);
        }
        block.append(bar, box);
        return block;
    }
    
    // --- Structure ---
    
    /** Sort the text into its idea and its steps. Without "Check your work" it has no known structure. */
    function split(fragment) {
        const idea = [];
        const parts = [];
        [...fragment.childNodes].forEach(node => {
            if (node.localName === 'h3') parts.push({ title: node, nodes: [] });
            else (parts.length ? parts[parts.length - 1].nodes : idea).push(node);
        });
        const nameOf = part => part.title.textContent.trim().toLowerCase();
        return parts.some(part => nameOf(part) === CHECK)
            ? { idea, parts: parts.map(part => ({ ...part, type: { [CHECK]: 'check', [NOTE]: 'note' }[nameOf(part)] || 'step' })) }
            : null;
    }
    
    function createPart({ title, nodes, type }, number, level) {
        const part = el('details', `solution-part is-${type}`);
        const summary = el('summary');
        const mark = el('span', 'part-mark', { check: '✓', note: 'i' }[type] || String(number));
        if (type !== 'step') mark.setAttribute('aria-hidden', 'true');
        const heading = el(`h${level}`);
        heading.append(...title.childNodes);
        summary.append(mark, heading);
        const body = el('div', 'part-body');
        body.append(...nodes);
        part.append(summary, body);
        return part;
    }
    
    /**
     * Show a solution
     * @param {HTMLElement} container
     * @param {string} markdown
     * @param {Object} [options]
     * @param {number} [options.level] - Level of the headings of the steps
     * @param {boolean} [options.isOpen] - Show all steps at once, where there is nothing left to spoil
     * @param {Object} [options.saved] - { open, copied } from onChange, to show it as it was left
     * @param {Function} [options.onChange] - Gets { open: [indexes of the open steps], copied: index of the last copied block }
     * @param {Function} [options.onCopy] - Gets the text of a copied block
     */
    function show(container, markdown, { level = 3, isOpen = false, saved = {}, onChange = () => {}, onCopy = () => {} } = {}) {
        container.classList.add('solution');
        container.removeAttribute('aria-busy');
        if (!markdown) {
            container.replaceChildren(el('p', 'solution-state', 'This question has no written solution yet.'));
            return;
        }
        
        const fragment = window.ckbMarkdown(markdown);
        const status = el('p', 'visually-hidden');
        status.setAttribute('role', 'status');
        const blocks = [];
        let copied = saved.copied ?? -1;
        let parts = [];
        const tell = () => onChange({ open: parts.flatMap((part, index) => (part.open ? [index] : [])), copied });
        // The last copied block is marked, to find the way back to it from the terminal
        const markCopied = () => blocks.forEach((block, index) => {
            block.classList.toggle('is-copied', index === copied);
            const label = block.querySelector('.code-label');
            label.textContent = label.textContent.replace(LAST, '') + (index === copied ? LAST : '');
        });
        async function copyBlock(text, block) {
            onCopy(text);
            if (!await copy(text)) {
                notify('Could not copy. Select the text and copy it yourself.');
                return;
            }
            copied = blocks.indexOf(block);
            markCopied();
            status.textContent = '';
            requestAnimationFrame(() => { status.textContent = 'Copied, ready to paste'; });
            tell();
        }
        fragment.querySelectorAll('pre').forEach(pre => {
            const block = createCode(pre, copyBlock);
            blocks.push(block);
            pre.replaceWith(block);
        });
        markCopied();
        fragment.querySelectorAll(':not(pre) > code').forEach(code => {
            const text = code.textContent;
            // The code of the blocks is one element per line
            if (code.childElementCount) return;
            code.replaceChildren();
            appendWords(code, text, '');
        });
        
        const structure = split(fragment);
        if (!structure) {
            fragment.querySelectorAll('h3').forEach(heading => {
                const other = el(`h${level}`);
                other.append(...heading.childNodes);
                heading.replaceWith(other);
            });
            const text = el('div', 'solution-text');
            text.append(fragment);
            container.replaceChildren(text, status);
            return;
        }
        
        let number = 0;
        parts = structure.parts.map(part => createPart(part, part.type === 'step' ? ++number : 0, level));
        parts.forEach((part, index) => { part.open = saved.open ? saved.open.includes(index) : isOpen; });
        const idea = el('div', 'solution-idea');
        idea.append(...structure.idea);
        const bar = el('div', 'solution-bar');
        const toggle = el('button', 'btn btn-secondary btn-sm');
        toggle.type = 'button';
        const isAllOpen = () => parts.every(part => part.open);
        const renderToggle = () => { toggle.textContent = isAllOpen() ? 'Close all steps' : 'Show all steps'; };
        toggle.addEventListener('click', () => {
            const opens = !isAllOpen();
            parts.forEach(part => { part.open = opens; });
        });
        parts.forEach(part => part.addEventListener('toggle', () => {
            renderToggle();
            tell();
        }));
        renderToggle();
        bar.append(el('p', '', number ? count(number, 'step') : ''), toggle);
        const list = el('div', 'solution-parts');
        list.append(...parts);
        container.replaceChildren(...[structure.idea.length && idea, !isOpen && bar, list, status].filter(Boolean));
    }
    
    /**
     * Load a solution and show it. Says that it is loading, and offers another try when it fails.
     * @param {HTMLElement} container
     * @param {Function} fetchMarkdown - Returns a promise of the text
     * @param {Object} [options] - As above
     * @returns {Promise<boolean>} true when the solution is shown
     */
    async function load(container, fetchMarkdown, options) {
        container.classList.add('solution');
        container.setAttribute('aria-busy', 'true');
        const note = el('p', 'solution-state', 'Loading the solution...');
        note.setAttribute('role', 'status');
        container.replaceChildren(note);
        try {
            const markdown = await fetchMarkdown();
            // Something else can be shown there by now
            if (note.isConnected) show(container, markdown, options);
            return true;
        } catch (error) {
            console.error('Error loading the solution:', error);
            if (!note.isConnected) return false;
            container.removeAttribute('aria-busy');
            const message = el('p', '', 'The solution could not be loaded. Check that CK-B is running, then try again.');
            message.setAttribute('role', 'alert');
            const button = el('button', 'btn btn-secondary btn-sm', 'Try again');
            button.type = 'button';
            button.addEventListener('click', () => load(container, fetchMarkdown, options));
            const box = el('div', 'solution-state is-error');
            box.append(message, button);
            container.replaceChildren(box);
            return false;
        }
    }
    
    return { show, load };
})();
