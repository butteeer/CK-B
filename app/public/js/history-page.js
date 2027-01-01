/**
 * History page: everything someone did, with a search and filters. Needs history.js.
 */
(function() {
    const PAGE = 50; // Rows that are added at a time
    const FILTERS = ['category', 'topic', 'when', 'from', 'to', 'order'];
    
    const { el, count, categoryTitle, sortCategories } = window.ckbUi;
    const { KINDS, createRow, describeDay, dayOf, shiftDay } = window.ckbHistory;
    const $ = id => document.getElementById(id);
    const search = $('historySearch');
    
    let rows = [];
    let kind = '';
    let shown = PAGE;
    
    load();
    
    async function load() {
        $('historyNote').hidden = false;
        $('historyNote').textContent = 'Loading your history...';
        let history;
        try {
            history = await window.ckbHistory.load();
        } catch (error) {
            console.error('Error loading the history:', error);
            const retry = el('button', 'btn btn-secondary', 'Try again');
            retry.type = 'button';
            // The account is only loaded once for a page
            retry.addEventListener('click', () => window.location.reload());
            $('historyNote').replaceChildren("Your history can't be loaded right now.", retry);
            return;
        }
        rows = history.rows;
        $('browserNote').hidden = Boolean(history.user) || rows.length === 0;
        if (rows.length === 0) {
            const link = el('a', 'btn btn-primary', 'Practice a question');
            link.href = '/practice';
            $('historyNote').replaceChildren('Nothing here yet. Check an answer or finish an exam, and you will find it here.', link);
            return;
        }
        const categories = sortCategories(rows.filter(row => row.category));
        $('categoryFilter').append(...categories.map(value => new Option(categoryTitle(value, rows), value)));
        $('topicFilter').append(...[...new Set(rows.map(row => row.topic).filter(Boolean))].sort().map(value => new Option(value, value)));
        $('kindSwitch').append(...Object.keys(KINDS).map(value => {
            const button = el('button');
            button.type = 'button';
            button.dataset.kind = value;
            return button;
        }));
        ['fromFilter', 'toFilter'].forEach(id => { $(id).max = dayOf(Date.now()); });
        readAddress();
        $('historyNote').hidden = true;
        $('historyContent').hidden = false;
        render();
    }
    
    // The filters are part of the address, so going back from a question shows the same list
    function readAddress() {
        const params = new URLSearchParams(window.location.search);
        kind = params.get('result') in KINDS ? params.get('result') : '';
        search.value = params.get('q') || '';
        FILTERS.forEach(name => {
            const filter = $(`${name}Filter`);
            filter.value = params.get(name) || '';
            if (filter.selectedIndex < 0) filter.value = '';
        });
        if ($('fromFilter').value || $('toFilter').value) $('whenFilter').value = 'dates';
    }
    
    function saveAddress() {
        const params = new URLSearchParams();
        if (kind) params.set('result', kind);
        FILTERS.forEach(name => {
            if ($(`${name}Filter`).value) params.set(name, $(`${name}Filter`).value);
        });
        if (params.has('from') || params.has('to')) params.delete('when');
        if (search.value.trim()) params.set('q', search.value.trim());
        history.replaceState(null, '', `/history${params.size ? `?${params}` : ''}`);
    }
    
    function readPeriod() {
        const today = dayOf(Date.now());
        const when = $('whenFilter').value;
        if (when === 'dates') return [$('fromFilter').value, $('toFilter').value];
        return when ? [shiftDay(today, 1 - Number(when)), ''] : ['', ''];
    }
    
    /** Everything that fits the filters, except the kind of result */
    function findRows() {
        const words = search.value.toLowerCase().split(/\s+/).filter(Boolean);
        const [from, to] = readPeriod();
        const category = $('categoryFilter').value;
        const topic = $('topicFilter').value;
        return rows.filter(row => {
            const text = `${row.title} ${row.topic || ''} ${row.category || ''} ${row.name || ''}`.toLowerCase();
            return (!category || row.category === category)
                && (!topic || row.topic === topic)
                && (!from || row.day >= from)
                && (!to || row.day <= to)
                && words.every(word => text.includes(word));
        });
    }
    
    function render() {
        $('dates').hidden = $('whenFilter').value !== 'dates';
        const found = findRows();
        $('kindSwitch').querySelectorAll('button').forEach(button => {
            const { name, has } = KINDS[button.dataset.kind];
            button.textContent = `${name} (${found.filter(has).length})`;
            button.setAttribute('aria-pressed', button.dataset.kind === kind);
        });
        const matches = found.filter(KINDS[kind].has);
        if ($('orderFilter').value === 'oldest') matches.reverse();
        
        const isFiltered = window.location.search !== '';
        $('resultCount').textContent = count(matches.length, 'result');
        $('clearFilters').hidden = !isFiltered;
        
        // One heading for each day
        const groups = new Map();
        matches.slice(0, shown).forEach(row => groups.set(row.day, [...(groups.get(row.day) || []), row]));
        $('historyDays').replaceChildren(...[...groups].map(([day, items]) => {
            const list = el('ul', 'history-list');
            list.append(...items.map(row => createRow(row, { when: new Date(row.at).toLocaleTimeString('en', { hour: '2-digit', minute: '2-digit', hourCycle: 'h23' }) })));
            const section = el('section');
            section.append(el('h2', '', describeDay(day)), list);
            return section;
        }));
        if (matches.length === 0) $('historyDays').append(el('p', 'grid-note', 'Nothing in your history fits these filters.'));
        $('moreBtn').hidden = matches.length <= shown;
        $('moreBtn').textContent = `Show ${Math.min(PAGE, matches.length - shown)} more`;
    }
    
    function applyFilters() {
        shown = PAGE;
        saveAddress();
        render();
    }
    
    $('kindSwitch').addEventListener('click', event => {
        const button = event.target.closest('button');
        if (!button) return;
        kind = button.dataset.kind;
        applyFilters();
    });
    $('whenFilter').addEventListener('change', () => {
        if ($('whenFilter').value !== 'dates') ['fromFilter', 'toFilter'].forEach(id => { $(id).value = ''; });
    });
    FILTERS.forEach(name => $(`${name}Filter`).addEventListener('change', applyFilters));
    search.addEventListener('input', () => {
        clearTimeout(search.timer);
        search.timer = setTimeout(applyFilters, 200);
    });
    $('clearFilters').addEventListener('click', () => {
        kind = '';
        search.value = '';
        FILTERS.forEach(name => { $(`${name}Filter`).value = ''; });
        applyFilters();
        search.focus();
    });
    $('moreBtn').addEventListener('click', () => {
        const before = $('historyDays').querySelectorAll('.history-row').length;
        shown += PAGE;
        render();
        // Go on with the keyboard where the new rows start
        $('historyDays').querySelectorAll('.history-row')[before]?.querySelector('a')?.focus({ preventScroll: true });
    });
})();
