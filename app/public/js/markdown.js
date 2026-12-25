/**
 * Renders the small part of Markdown that questions and solutions use.
 *
 * Everything becomes a text node, never HTML, because anyone can write a question.
 */
window.ckbMarkdown = function(markdown) {
    const fragment = document.createDocumentFragment();
    let list = null;
    
    function appendInline(parent, text) {
        text.split(/(`[^`]+`|\*\*[^*]+\*\*)/).forEach(part => {
            const isCode = /^`[^`]+`$/.test(part);
            const isBold = /^\*\*[^*]+\*\*$/.test(part);
            if (!isCode && !isBold) {
                parent.append(part);
                return;
            }
            const node = document.createElement(isCode ? 'code' : 'strong');
            node.textContent = isCode ? part.slice(1, -1) : part.slice(2, -2);
            parent.append(node);
        });
    }
    
    function appendBlock(parent, tag, text) {
        const node = document.createElement(tag);
        appendInline(node, text);
        parent.append(node);
    }
    
    // Odd parts are the insides of ``` fences
    markdown.split(/^```.*\n([\s\S]*?)^```[ \t]*$/m).forEach((part, index) => {
        if (index % 2 === 1) {
            list = null;
            const pre = document.createElement('pre');
            const code = document.createElement('code');
            code.textContent = part.trimEnd();
            pre.append(code);
            fragment.append(pre);
            return;
        }
        part.split('\n').forEach(line => {
            const text = line.trim();
            const heading = text.match(/^#{1,6}\s+(.*)$/);
            const item = text.match(/^[-*]\s+(.*)$/);
            if (item) {
                if (!list) {
                    list = document.createElement('ul');
                    fragment.append(list);
                }
                appendBlock(list, 'li', item[1]);
                return;
            }
            list = null;
            if (heading) appendBlock(fragment, 'h3', heading[1]);
            else if (text) appendBlock(fragment, 'p', text);
        });
    });
    return fragment;
};
