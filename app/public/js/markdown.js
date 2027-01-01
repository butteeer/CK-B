/**
 * Renders the small part of Markdown that questions and solutions use.
 *
 * Everything becomes a text node, never HTML, because anyone can write a question.
 */
window.ckbMarkdown = function(markdown) {
    const fragment = document.createDocumentFragment();
    let list = null;
    let rows = null;
    
    function appendInline(parent, text) {
        text.split(/(`[^`]+`|\*\*[^*]+\*\*|\[[^\]]+\]\(https?:\/\/[^\s)]+\))/).forEach(part => {
            const link = part.match(/^\[([^\]]+)\]\((https?:\/\/[^\s)]+)\)$/);
            const isCode = /^`[^`]+`$/.test(part);
            const isBold = /^\*\*[^*]+\*\*$/.test(part);
            if (!link && !isCode && !isBold) {
                parent.append(part);
                return;
            }
            const node = document.createElement(link ? 'a' : isCode ? 'code' : 'strong');
            node.textContent = link ? link[1] : isCode ? part.slice(1, -1) : part.slice(2, -2);
            if (link) {
                node.href = link[2];
                node.target = '_blank';
                node.rel = 'noopener';
            }
            parent.append(node);
        });
    }
    
    function appendBlock(parent, tag, text) {
        const node = document.createElement(tag);
        appendInline(node, text);
        parent.append(node);
    }
    
    function appendItem(tag, text, number) {
        if (!list || list.localName !== tag) {
            list = document.createElement(tag);
            // A numbered list goes on after the code between its steps
            if (number > 1) list.start = number;
            fragment.append(list);
        }
        appendBlock(list, 'li', text);
    }
    
    // One line of a table: "| a | b |". The line under the headings only has dashes.
    function appendRow(text) {
        const cells = text.slice(1, -1).split('|').map(cell => cell.trim());
        if (rows && cells.every(cell => /^:?-+:?$/.test(cell))) return;
        const isHead = !rows;
        if (isHead) {
            const box = document.createElement('div');
            box.className = 'text-table';
            const table = document.createElement('table');
            rows = document.createElement('tbody');
            const head = document.createElement('thead');
            head.append(document.createElement('tr'));
            table.append(head, rows);
            box.append(table);
            fragment.append(box);
        }
        const row = isHead ? rows.previousSibling.firstChild : document.createElement('tr');
        cells.forEach(cell => appendBlock(row, isHead ? 'th' : 'td', cell));
        if (!isHead) rows.append(row);
    }
    
    // Of every four parts, the second is the space before a ``` fence, the third its language and the fourth its inside
    markdown.replace(/\r/g, '').split(/^([ \t]*)```(.*)\n([\s\S]*?)^[ \t]*```[ \t]*$/m).forEach((part, index, parts) => {
        if (index % 4 === 1 || index % 4 === 2) return;
        if (index % 4 === 3) {
            list = rows = null;
            const pre = document.createElement('pre');
            const code = document.createElement('code');
            const language = parts[index - 1].trim();
            if (language) pre.dataset.language = language;
            // Code inside a list is indented as a whole
            const lines = part.trimEnd().split('\n');
            const indent = Math.min(...lines.filter(line => line.trim()).map(line => line.search(/\S/)));
            code.textContent = lines.map(line => line.slice(Number.isFinite(indent) ? indent : 0)).join('\n');
            pre.append(code);
            fragment.append(pre);
            return;
        }
        part.split('\n').forEach(line => {
            const text = line.trim();
            if (/^\|.*\|$/.test(text)) {
                list = null;
                appendRow(text);
                return;
            }
            rows = null;
            const heading = text.match(/^#{1,6}\s+(.*)$/);
            const item = text.match(/^[-*]\s+(.*)$/);
            const step = text.match(/^(\d+)[.)]\s+(.*)$/);
            if (item) {
                appendItem('ul', item[1]);
                return;
            }
            if (step) {
                appendItem('ol', step[2], Number(step[1]));
                return;
            }
            // Blank lines between the items of a list don't end it
            if (!text) return;
            list = null;
            if (heading) appendBlock(fragment, 'h3', heading[1]);
            else appendBlock(fragment, 'p', text);
        });
    });
    return fragment;
};

/**
 * Split the answers of an exam into one part per question, like the server does
 * @returns {Array<Object>} [{ id, title, body }]
 */
window.ckbSplitAnswers = function(markdown) {
    const parts = markdown.replace(/\r/g, '').split(/^## Question (\d+)[ \t]*[:.-]?[ \t]*(.*)$/m);
    const answers = [];
    for (let index = 1; index < parts.length; index += 3) {
        answers.push({ id: parts[index], title: parts[index + 1].trim(), body: parts[index + 2].trim() });
    }
    return answers;
};
