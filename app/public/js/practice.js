/**
 * Practice page: the list of questions, and one question's own view at /practice?question=<id>
 */
(function() {
    const API = '/facilitator/api/v1';
    const FILTERS = ['topic', 'difficulty', 'status'];
    const LIST_KEY = 'ckb_practice_list';
    const CHOICE_KEY = 'ckb_random_choice';
    const SIZES = [['1', '1'], ['3', '3'], ['5', '5'], ['10', '10'], ['0', 'No limit']];
    const OPEN_ALL_UP_TO = 30; // With fewer questions, looking for the right topic takes longer than scrolling
    
    const { LEVELS, el, count, createLevel, createCategory, categoryName, categoryTitle, sortCategories, ask, tell, isPhone } = window.ckbUi;
    const $ = id => document.getElementById(id);
    const search = $('questionSearch');
    const siteTitle = document.title;
    
    let questions = [];
    let solved = window.ckbProgress.solved();
    let session = null;
    let daily = null;
    let machines = null; // If this computer can run virtual machines, see vmService.js on the server
    let month = ''; // The month in the calendar, like "2026-12"
    let category = '';
    let openTopics = new Set();
    let choice = readChoice(); // What random practice picks from
    let shownQuestion = ''; // ID of the question in its own view
    
    const environment = window.ckbEnvironment;
    const needsMachines = question => question.needs === 'vm';
    const linkTo = question => `/practice?question=${encodeURIComponent(question.id)}`;
    const isOpenNow = question => session?.info?.practice?.id === question.id && session.status !== 'PREPARATION_FAILED';
    
    window.ckbSession.watch(changed => {
        session = changed;
        if (questions.length > 0) render();
    });
    loadQuestions();
    window.ckbDaily.watch(showDaily, text => { $('dailyTimeLeft').textContent = text; });
    
    async function loadQuestions() {
        showNote('Loading questions...');
        try {
            [questions] = await Promise.all([fetchQuestions(), window.ckbProgress.ready]);
        } catch (error) {
            console.error('Error loading questions:', error);
            showNote('The questions could not be loaded.', 'Try again', loadQuestions);
            return;
        }
        fillFilter('topic', [...new Set(questions.map(question => question.topic))].sort());
        fillFilter('difficulty', LEVELS);
        fillRandom();
        $('environmentPanel').hidden = !questions.some(needsMachines);
        if (questions.some(needsMachines)) checkMachines(); // Not awaited, the answer can take some seconds
        readAddress();
        openTopics = new Set(readList().open);
        if (openTopics.size === 0) openMatchingTopics();
        render();
        const id = new URLSearchParams(window.location.search).get('question');
        if (id && !questions.some(question => question.id === id)) {
            tell({ title: 'This question does not exist', text: 'It may have been removed. Here are all the others.' });
        }
    }
    
    async function fetchQuestions() {
        const response = await fetch(`${API}/practice/questions?environment=${environment.get()}`);
        if (!response.ok) throw new Error(`Status ${response.status}`);
        return response.json();
    }
    
    function showNote(message, buttonText, onClick) {
        const note = el('div', 'grid-note', message);
        if (buttonText) {
            const button = el('button', 'btn btn-secondary', buttonText);
            button.type = 'button';
            button.addEventListener('click', onClick);
            note.append(el('br'), button);
        }
        $('questionGroups').replaceChildren(note);
    }
    
    // --- Address ---
    
    function fillFilter(name, values) {
        $(`${name}Filter`).append(...values.map(value => new Option(value, value)));
    }
    
    // The filters are part of the address, so a filtered list can be shared
    function readAddress() {
        const params = new URLSearchParams(window.location.search);
        if (params.has('question')) return;
        category = questions.some(question => question.category === params.get('category')) ? params.get('category') : '';
        search.value = params.get('q') || '';
        FILTERS.forEach(name => {
            const filter = $(`${name}Filter`);
            filter.value = params.get(name) || '';
            if (filter.selectedIndex < 0) filter.value = '';
        });
    }
    
    function listAddress() {
        const params = new URLSearchParams();
        if (category) params.set('category', category);
        FILTERS.forEach(name => {
            if ($(`${name}Filter`).value) params.set(name, $(`${name}Filter`).value);
        });
        if (search.value.trim()) params.set('q', search.value.trim());
        return `/practice${params.size ? `?${params}` : ''}`;
    }
    
    // Coming back from a question should show the same list again
    function readList() {
        try {
            const { address, open } = JSON.parse(sessionStorage.getItem(LIST_KEY));
            return address === listAddress() ? { open } : { open: [] };
        } catch (error) {
            return { open: [] };
        }
    }
    
    function saveList() {
        try {
            sessionStorage.setItem(LIST_KEY, JSON.stringify({ address: listAddress(), open: [...openTopics] }));
        } catch (error) {
            // Storage can be turned off. The list then starts closed.
        }
    }
    
    // Show the view that matches the address
    function render() {
        solved = window.ckbProgress.solved();
        const id = new URLSearchParams(window.location.search).get('question');
        const question = questions.find(candidate => candidate.id === id);
        $('listView').hidden = Boolean(question);
        $('questionView').hidden = !question;
        document.title = question ? `${question.title} | CK-B` : siteTitle;
        if (question) renderQuestion(question);
        else renderList();
    }
    
    window.addEventListener('popstate', () => {
        const before = shownQuestion;
        readAddress();
        render();
        // The focus was in the view that is gone now
        if ($('questionView').hidden) document.querySelector(`.question-link[data-id="${CSS.escape(before)}"]`)?.focus({ preventScroll: true });
        else $('questionTitle').focus();
    });
    
    // Follow links between the views without loading the page again
    document.addEventListener('click', event => {
        const link = event.target.closest('a[data-view]');
        if (!link || event.ctrlKey || event.metaKey || event.shiftKey || event.button !== 0) return;
        event.preventDefault();
        // Remember that the list is one step back
        history.pushState({ hasList: !$('listView').hidden }, '', link.getAttribute('href'));
        render();
        window.scrollTo(0, 0);
        $('questionTitle').focus();
    });
    
    $('backLink').addEventListener('click', event => {
        if (event.ctrlKey || event.metaKey || event.shiftKey) return;
        event.preventDefault();
        if (history.state?.hasList) {
            history.back(); // The browser also goes back to the old place in the list
            return;
        }
        history.pushState(null, '', listAddress());
        render();
        window.scrollTo(0, 0);
    });
    
    // --- Containers or virtual machines ---
    
    async function checkMachines() {
        try {
            const response = await fetch(`${API}/practice/virtual-machines`);
            if (!response.ok) throw new Error(`Status ${response.status}`);
            machines = await response.json();
        } catch (error) {
            // The server checks it again when a question is started
            console.error('Error checking the virtual machines:', error);
            return;
        }
        // The choice was made before something changed on this computer
        if (!canUseMachines() && environment.get() === 'vm') await chooseEnvironment('containers');
        else render();
    }
    
    // Memory can be freed at any time, so it only matters at the start
    const canUseMachines = () => !machines || machines.available || machines.reason === 'memory';
    
    function renderEnvironment() {
        const number = questions.filter(needsMachines).length;
        $('vmCount').textContent = `Needed for ${count(number, 'question')}.`;
        $('environmentPanel').querySelectorAll('input').forEach(input => {
            input.checked = input.value === environment.get();
            input.disabled = input.value === 'vm' && !canUseMachines();
        });
        $('vmNote').textContent = describeMachines();
    }
    
    function describeMachines() {
        if (!canUseMachines()) return `You can't choose virtual machines here. ${machines.message}`;
        if (!machines || environment.get() !== 'vm') return '';
        if (!machines.available) return machines.message;
        return `${machines.prepared.ready
            ? 'These questions open in about a minute.'
            : 'The first start downloads Ubuntu and Kubernetes, which takes 5 to 10 minutes. After that, a question opens in about a minute.'} All other questions still run in containers.`;
    }
    
    async function chooseEnvironment(value) {
        const before = environment.get();
        environment.set(value);
        try {
            questions = await fetchQuestions();
        } catch (error) {
            console.error('Error loading questions:', error);
            environment.set(before);
            tell({ title: 'CK-B could not be reached', text: 'Please try again in a moment.' });
        }
        render();
    }
    
    $('environmentPanel').addEventListener('change', event => chooseEnvironment(event.target.value));
    $('unlockBtn').addEventListener('click', async () => {
        await chooseEnvironment('vm');
        $('questionTitle').focus();
    });
    
    // --- Daily challenge ---
    
    const monthOf = date => date.slice(0, 7);
    
    function showDaily(loaded) {
        // Go along when a new month starts, but not when someone looks at an older one
        if (loaded && (!daily || month === monthOf(daily.today))) month = monthOf(loaded.today);
        daily = loaded;
        ['skipDaily', 'dailyHint', 'dailyNext', 'calendarToggle', 'dailyCalendar'].forEach(id => { $(id).hidden = !daily; });
        $('dailyQuestion').classList.toggle('is-note', !daily);
        if (daily) {
            renderDaily();
        } else {
            $('dailyQuestion').textContent = "Today's challenge can't be loaded right now.";
            $('dailyMeta').replaceChildren();
        }
        
        // Solved in another tab, then the list has to follow
        const isNews = questions.length > 0 && daily?.completed.has(daily.today) && !solved.has(daily.question.id);
        if (isNews) window.ckbProgress.markSolved(daily.question.id);
        // A question's own view says when it is today's
        if (isNews || !$('questionView').hidden) render();
    }
    
    function renderDaily() {
        const { question, today } = daily;
        const state = window.ckbDaily.stateOf(daily, today, question.id);
        const link = el('a', '', question.title);
        link.href = linkTo(question);
        link.dataset.view = '';
        $('dailyQuestion').replaceChildren(link);
        $('dailyMeta').replaceChildren(createCategory(question), createLevel(question.difficulty));
        if (state === 'completed') $('dailyMeta').append(el('span', 'daily-done', '✓ Completed'));
        $('dailyHint').textContent = state === 'solved'
            ? `Solved before. Solve it again today to complete the challenge. ${window.ckbDaily.formatStreak(daily.streak)}.`
            : `${window.ckbDaily.formatStreak(daily.streak)}.`;
        renderMonth();
    }
    
    function renderMonth() {
        const { formatDate, shiftDay } = window.ckbDaily;
        const first = `${month}-01`;
        const byDate = new Map(daily.days.map(day => [day.date, day]));
        $('monthTitle').textContent = formatDate(first, { month: 'long', year: 'numeric' });
        const firstDay = [daily.days[0].date, ...daily.completed].sort()[0];
        $('previousMonth').disabled = month <= monthOf(firstDay);
        $('nextMonth').disabled = month >= monthOf(daily.today);
        
        // Weeks start on Sunday, like in the calendar on the profile page
        const start = shiftDay(first, -new Date(first).getUTCDay());
        const names = el('tr');
        for (let weekday = 0; weekday < 7; weekday += 1) {
            const date = shiftDay(start, weekday);
            const name = el('th', '', formatDate(date, { weekday: 'short' }).slice(0, 2));
            name.scope = 'col';
            name.abbr = formatDate(date, { weekday: 'long' });
            names.append(name);
        }
        const head = el('thead');
        head.append(names);
        
        const body = el('tbody');
        for (let week = start; monthOf(week) <= month; week = shiftDay(week, 7)) {
            const row = el('tr');
            for (let weekday = 0; weekday < 7; weekday += 1) {
                const date = shiftDay(week, weekday);
                const cell = el('td');
                if (monthOf(date) === month) cell.append(createDay(date, byDate.get(date)));
                row.append(cell);
            }
            body.append(row);
        }
        $('monthTable').replaceChildren(head, body);
    }
    
    function createDay(date, day) {
        const { formatDate, stateOf, STATE_TEXT } = window.ckbDaily;
        const node = el(day ? 'a' : 'span', 'month-day', String(Number(date.slice(8))));
        if (date === daily.today) node.setAttribute('aria-current', 'date');
        const state = stateOf(daily, date, day?.id);
        node.dataset.state = state;
        // Days to come, and days whose question was removed. Those can still be completed.
        if (!day) {
            if (state) node.append(el('span', 'visually-hidden', `, ${STATE_TEXT[state]}`));
            return node;
        }
        
        node.href = linkTo(day);
        node.dataset.view = '';
        node.title = day.title;
        node.setAttribute('aria-label', `${formatDate(date, { month: 'long', day: 'numeric' })}: ${day.title}, ${categoryName(day)}, ${day.difficulty}, ${STATE_TEXT[state]}`);
        return node;
    }
    
    function changeMonth(event, offset) {
        const date = new Date(`${month}-01`);
        date.setUTCMonth(date.getUTCMonth() + offset);
        month = monthOf(date.toISOString());
        renderMonth();
        // A disabled button loses the focus, so hand it to the other one
        if (event.currentTarget.disabled) $(offset < 0 ? 'nextMonth' : 'previousMonth').focus();
    }
    
    $('previousMonth').addEventListener('click', event => changeMonth(event, -1));
    $('nextMonth').addEventListener('click', event => changeMonth(event, 1));
    
    // Past the days of the calendar with one key
    $('skipDaily').addEventListener('click', () => ($('randomPanel').hidden ? search : $('randomPanel').querySelector('button')).focus());
    
    // Small screens show the calendar only when asked, so the questions stay in reach
    $('calendarToggle').addEventListener('click', () => {
        const isOpen = $('dailyPanel').classList.toggle('is-open');
        $('calendarToggle').setAttribute('aria-expanded', isOpen);
    });
    
    // --- Random practice ---
    
    function readChoice() {
        const normal = { category: '', topic: '', difficulty: '', size: '1', skipSolved: false };
        try {
            return { ...normal, ...JSON.parse(localStorage.getItem(CHOICE_KEY)) };
        } catch (error) {
            return normal;
        }
    }
    
    function fillRandom() {
        const options = {
            category: [['', 'All'], ...sortCategories(questions).map(value => [value, categoryTitle(value, questions)])],
            difficulty: [['', 'Any'], ...LEVELS.map(level => [level, level])],
            size: SIZES
        };
        Object.entries(options).forEach(([name, values]) => {
            // A saved choice can be gone
            if (!values.some(([value]) => value === choice[name])) [[choice[name]]] = values;
            $('randomPanel').querySelector(`[data-choice="${name}"]`).append(...values.map(([value, text]) => {
                const button = el('button', '', text);
                button.type = 'button';
                button.dataset.value = value;
                return button;
            }));
        });
        $('randomPanel').hidden = false;
    }
    
    // The questions that fit the choices, the solved ones as well
    function randomPool({ category, topic, difficulty } = choice) {
        return questions.filter(question => !question.isLocked && (!category || question.category === category)
            && (!topic || question.topic === topic)
            && (!difficulty || question.difficulty === difficulty));
    }
    
    function renderRandom() {
        const topics = [...new Set(randomPool({ category: choice.category }).map(question => question.topic))].sort();
        if (!topics.includes(choice.topic)) choice.topic = '';
        $('randomTopic').replaceChildren(new Option('All topics', ''), ...topics.map(topic => new Option(topic, topic)));
        $('randomTopic').value = choice.topic;
        $('randomSkipSolved').checked = choice.skipSolved;
        // A phone is for reading, so there it only shows one
        $('randomSizeField').hidden = isPhone();
        $('randomPanel').querySelectorAll('[data-choice] button').forEach(button => {
            const { choice: name } = button.parentElement.dataset;
            const { value } = button.dataset;
            button.setAttribute('aria-pressed', value === choice[name]);
            button.disabled = name === 'difficulty' && value !== choice.difficulty && randomPool({ ...choice, difficulty: value }).length === 0;
        });
        
        const pool = randomPool();
        const total = pool.filter(question => !choice.skipSolved || !solved.has(question.id)).length;
        $('randomSummary').textContent = describeRandom(total, pool.length);
        $('randomStart').disabled = total === 0;
        $('randomStart').textContent = isPhone() ? 'Show me one' : 'Start';
    }
    
    function describeRandom(total, all) {
        const size = isPhone() ? 1 : Number(choice.size);
        if (all === 0) return 'No questions fit these choices. Try another difficulty or topic.';
        if (total === 0) return 'You already solved all of these.';
        if (size === 0) return `Random questions from ${total}, until you stop`;
        if (total > size) return `${count(size, 'random question')} from ${total}`;
        return total === 1 ? 'The only question that fits' : `All ${total} questions that fit, in random order`;
    }
    
    function choose(name, value) {
        choice[name] = value;
        renderRandom();
        try {
            localStorage.setItem(CHOICE_KEY, JSON.stringify(choice));
        } catch (error) {
            // Storage can be turned off. The choice is then only for now.
        }
    }
    
    $('randomPanel').addEventListener('click', event => {
        const button = event.target.closest('[data-choice] button');
        if (button) choose(button.parentElement.dataset.choice, button.dataset.value);
    });
    $('randomTopic').addEventListener('change', () => choose('topic', $('randomTopic').value));
    $('randomSkipSolved').addEventListener('change', () => choose('skipSolved', $('randomSkipSolved').checked));
    
    $('randomStart').addEventListener('click', async () => {
        const open = session?.info?.practice;
        const round = window.ckbRandom.create({
            pool: randomPool().map(question => question.id),
            size: isPhone() ? 1 : Number(choice.size),
            onlyUnsolved: choice.skipSolved
        }, open?.id, solved);
        const question = round && questions.find(candidate => candidate.id === round.order[0]);
        if (!question) return;
        if (isPhone()) {
            history.pushState({ hasList: true }, '', linkTo(question));
            render();
            window.scrollTo(0, 0);
            $('questionTitle').focus();
            return;
        }
        // Practice questions share a cluster, so nothing else asks before the open one is lost
        if (open && session.status === 'READY' && open.id !== question.id && !solved.has(open.id)) {
            const isSure = await ask({
                title: 'Leave your open question?',
                text: `"${session.info.name}" is still open and isn't solved yet. The cluster is cleaned for the random question, so what you did there is lost.`,
                action: 'Start random practice',
                cancel: 'Keep it open'
            });
            if (!isSure) return;
        }
        startQuestion(question, () => window.ckbRandom.save(round));
    });
    
    // --- List ---
    
    function visibleQuestions() {
        const words = search.value.toLowerCase().split(/\s+/).filter(Boolean);
        const status = $('statusFilter').value;
        return questions.filter(question => {
            const text = `${question.title} ${question.question || ''} ${question.concepts.join(' ')} ${question.topic} ${categoryName(question)}`.toLowerCase();
            return (!category || question.category === category)
                && ['topic', 'difficulty'].every(name => !$(`${name}Filter`).value || question[name] === $(`${name}Filter`).value)
                && (!status || (status === 'solved') === solved.has(question.id))
                && words.every(word => text.includes(word));
        });
    }
    
    function groupByTopic(matches) {
        const groups = new Map();
        matches.forEach(question => groups.set(question.topic, [...(groups.get(question.topic) || []), question]));
        return [...groups].sort(([a], [b]) => a.localeCompare(b));
    }
    
    function openMatchingTopics() {
        const matches = visibleQuestions();
        const isNarrow = search.value.trim() || $('topicFilter').value || matches.length <= OPEN_ALL_UP_TO;
        openTopics = new Set(isNarrow ? matches.map(question => question.topic) : []);
    }
    
    function renderList() {
        const solvedCount = questions.filter(question => solved.has(question.id)).length;
        const openCount = questions.filter(question => !question.isLocked || solved.has(question.id)).length;
        $('progressText').textContent = `${solvedCount} of ${openCount} solved`;
        $('progressMeter').max = openCount;
        $('progressMeter').value = solvedCount;
        $('progressHint').hidden = window.ckbProgress.isSaved() || window.ckbProgress.isUnavailable();
        $('progressNote').hidden = !window.ckbProgress.isUnavailable();
        renderEnvironment();
        renderCategories();
        renderRandom();
        
        const matches = visibleQuestions();
        const groups = groupByTopic(matches);
        const total = groups.reduce((sum, [, items]) => sum + items.length, 0);
        $('resultCount').textContent = groups.length > 1 ? `${count(total, 'question')} in ${count(groups.length, 'topic')}` : count(total, 'question');
        $('clearFilters').hidden = listAddress() === '/practice' || total === 0;
        if (total === 0) showNote('No questions match these filters.', 'Clear filters', clearFilters);
        else $('questionGroups').replaceChildren(...groups.map(createGroup));
        renderToggle();
        saveList();
    }
    
    function renderCategories() {
        const createOption = (value, name, number) => {
            const button = el('button', '', `${name} (${number})`);
            button.type = 'button';
            button.dataset.category = value;
            button.setAttribute('aria-pressed', value === category);
            return button;
        };
        const focused = document.activeElement?.dataset.category;
        $('categorySwitch').replaceChildren(
            createOption('', 'All', questions.length),
            ...sortCategories(questions).map(value => createOption(value, categoryTitle(value, questions), questions.filter(question => question.category === value).length))
        );
        if (focused !== undefined) $('categorySwitch').querySelector(`[data-category="${CSS.escape(focused)}"]`)?.focus();
    }
    
    function createGroup([topic, items]) {
        const group = el('details', 'topic');
        group.open = openTopics.has(topic);
        const solvedCount = items.filter(question => solved.has(question.id)).length;
        const progress = $('statusFilter').value ? count(items.length, 'question') : `${solvedCount} of ${items.length} solved`;
        
        const summary = el('summary');
        const bar = el('span', 'topic-bar');
        bar.setAttribute('aria-hidden', 'true');
        const fill = el('i');
        fill.style.width = `${(solvedCount / items.length) * 100}%`;
        bar.append(fill);
        summary.append(el('h3', '', topic), el('span', 'topic-count', progress), ...($('statusFilter').value ? [] : [bar]));
        // Runs before the browser opens or closes it, also for the keyboard
        summary.addEventListener('click', () => {
            if (group.open) openTopics.delete(topic);
            else openTopics.add(topic);
            renderToggle();
            saveList();
        });
        
        const list = el('ul', 'question-list');
        list.append(...items.map(question => createRow(question)));
        group.append(summary, list);
        return group;
    }
    
    function createRow(question) {
        const row = el('li', `question-row${question.isLocked ? ' is-locked' : ''}`);
        const link = el('a', 'question-link', question.title);
        link.href = linkTo(question);
        link.dataset.view = '';
        link.dataset.id = question.id;
        
        const main = el('div', 'question-main');
        main.append(link);
        if (isOpenNow(question)) main.append(el('span', 'open-tag', 'Open now'));
        if (needsMachines(question)) main.append(el('span', 'machine-tag', question.isLocked ? 'Needs virtual machines' : 'Virtual machines'));
        row.append(question.isLocked && !solved.has(question.id) ? createLock() : createStatus(question), main, createCategory(question), createLevel(question.difficulty));
        return row;
    }
    
    function createStatus(question) {
        const isSolved = solved.has(question.id);
        const mark = el('span', `solved-mark${isSolved ? ' is-solved' : ''}`, isSolved ? '✓' : '');
        mark.setAttribute('role', 'img');
        mark.setAttribute('aria-label', isSolved ? 'Solved' : 'Not solved');
        return mark;
    }
    
    function createLock() {
        const lock = document.createElementNS('http://www.w3.org/2000/svg', 'svg');
        lock.setAttribute('class', 'lock');
        lock.setAttribute('viewBox', '0 0 24 24');
        lock.setAttribute('role', 'img');
        lock.setAttribute('aria-label', 'Locked');
        lock.innerHTML = '<path d="M7 11V8a5 5 0 0 1 10 0v3M6 11h12v9H6z" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/>';
        return lock;
    }
    
    const shownTopics = () => [...new Set(visibleQuestions().map(question => question.topic))];
    
    function renderToggle() {
        const topics = shownTopics();
        $('toggleTopics').hidden = topics.length < 2;
        $('toggleTopics').textContent = topics.every(topic => openTopics.has(topic)) ? 'Close all topics' : 'Open all topics';
    }
    
    $('toggleTopics').addEventListener('click', () => {
        const topics = shownTopics();
        openTopics = new Set(topics.every(topic => openTopics.has(topic)) ? [] : topics);
        renderList();
    });
    
    function applyFilters() {
        history.replaceState(history.state, '', listAddress());
        openMatchingTopics();
        renderList();
        // The new list can be shorter, so go back to its start when that is above the screen
        if ($('questionGroups').getBoundingClientRect().top < 0) $('categorySwitch').scrollIntoView();
    }
    
    function clearFilters() {
        category = '';
        search.value = '';
        FILTERS.forEach(name => { $(`${name}Filter`).value = ''; });
        applyFilters();
        search.focus({ preventScroll: true });
    }
    
    $('categorySwitch').addEventListener('click', event => {
        const button = event.target.closest('button');
        if (!button) return;
        category = button.dataset.category;
        applyFilters();
    });
    $('clearFilters').addEventListener('click', clearFilters);
    FILTERS.forEach(name => $(`${name}Filter`).addEventListener('change', applyFilters));
    search.addEventListener('input', () => {
        clearTimeout(search.timer);
        search.timer = setTimeout(applyFilters, 200);
    });
    
    // --- One question ---
    
    function renderQuestion(question) {
        const isNew = shownQuestion !== question.id;
        shownQuestion = question.id;
        $('backLink').href = listAddress();
        $('questionTitle').textContent = question.title;
        $('questionMeta').replaceChildren(
            createCategory(question),
            createLevel(question.difficulty),
            el('span', '', question.topic),
            el('span', '', count(question.points, 'point')),
            ...(needsMachines(question) ? [el('span', 'machine-tag', 'Virtual machines')] : []),
            ...(daily?.question.id === question.id ? [el('span', 'daily-tag', 'Daily challenge')] : []),
            ...(solved.has(question.id) ? [el('span', 'solved-note', '✓ Solved')] : [])
        );
        $('lockedPanel').hidden = !question.isLocked;
        $('questionPanel').hidden = Boolean(question.isLocked);
        if (question.isLocked) {
            $('unlockBtn').hidden = !canUseMachines();
            $('lockedNote').textContent = canUseMachines()
                ? 'Choose virtual machines to open it. All questions without this lock still run in containers.'
                : machines.message;
        }
        $('questionText').replaceChildren(window.ckbMarkdown(question.question || ''));
        window.ckbUi.addCopyButtons($('questionText'));
        if (isNew) {
            $('solutionContent').replaceChildren();
            showSolution(false);
        }
        renderActions(question);
        
        $('sourceNote').replaceChildren();
        if (question.source && /^https:\/\//.test(question.source.url)) {
            const link = el('a', '', question.source.name);
            link.href = question.source.url;
            link.target = '_blank';
            link.rel = 'noopener';
            $('sourceNote').append('Based on ', link, ` (${question.source.license})`);
        }
        
        const related = questions.filter(other => other.topic === question.topic && other.id !== question.id);
        const nearby = [...related.filter(other => other.category === question.category), ...related.filter(other => other.category !== question.category)];
        $('related').hidden = related.length === 0;
        $('relatedTitle').textContent = `More on ${question.topic}`;
        // The ones that are left to do come first
        $('relatedList').replaceChildren(...[...nearby.filter(other => !solved.has(other.id)), ...nearby.filter(other => solved.has(other.id))].slice(0, 5).map(createRow));
    }
    
    function startQuestion(question, onStarted) {
        const preview = el('div', 'question-text');
        preview.append(window.ckbMarkdown(question.question));
        window.ckbSession.start({ name: question.title, path: '/practice', body: { questionId: question.id }, preview, onStarted });
    }
    
    function renderActions(question) {
        const onPhone = isPhone();
        $('phoneNote').hidden = !onPhone;
        $('startPracticeBtn').className = `btn ${onPhone ? 'btn-secondary' : 'btn-primary'}`;
        $('shareQuestionBtn').className = `btn ${onPhone ? 'btn-primary' : 'btn-secondary'}`;
        $('shareQuestionBtn').textContent = onPhone ? 'Send the link to my computer' : 'Share';
        // What helps most comes first
        const buttons = [$('startPracticeBtn'), $('solutionBtn'), $('shareQuestionBtn')];
        if (buttons[0].matches(onPhone ? ':first-child' : ':last-child')) $('questionActions').append(...(onPhone ? buttons.reverse() : buttons));
        const isReady = session?.status === 'READY';
        $('startPracticeBtn').textContent = isOpenNow(question)
            ? isReady ? 'Go back to this question' : 'Show progress'
            : onPhone ? 'Start anyway' : 'Start practicing';
        $('startHint').textContent = describeStart(question);
        
        $('startPracticeBtn').onclick = () => startQuestion(question);
        $('shareQuestionBtn').onclick = () => window.ckbShare({
            title: question.title,
            text: onPhone ? '' : `Can you solve this ${question.category === 'Other' ? categoryName(question) : question.category} question? ${question.title}`,
            url: window.location.origin + linkTo(question)
        });
        $('solutionBtn').onclick = () => toggleSolution(question);
    }
    
    // What happens when the question is started
    function describeStart(question) {
        const name = session?.info?.name;
        if (isOpenNow(question)) return session.status === 'READY' ? 'This question is open, with your work in it.' : 'The environment of this question is being set up.';
        if (session?.info?.practice && session.status === 'READY') {
            const isSameKind = Boolean(session.info.practice.machines) === needsMachines(question);
            return `Your cluster is still running with "${name}". It is ${isSameKind ? 'cleaned' : 'replaced'} for this question, so your work there is lost.${isSameKind ? ' This takes about a minute.' : ''}`;
        }
        if (session && session.status !== 'PREPARATION_FAILED') return `"${name}" is still open, and only one environment can run at a time. You decide what happens to it when you start.`;
        if (needsMachines(question)) return describeMachines();
        return 'The first question takes 3 to 5 minutes to start, because it gets its own cluster. The next ones open in less than a minute.';
    }
    
    function showSolution(isShown) {
        $('solution').hidden = !isShown;
        $('solutionBtn').textContent = isShown ? 'Hide solution' : 'Show solution';
        $('solutionBtn').setAttribute('aria-expanded', isShown);
    }
    
    function toggleSolution(question) {
        const isShown = $('solution').hidden;
        showSolution(isShown);
        if (!isShown) return;
        if (!$('solutionContent').childElementCount) {
            window.ckbSolution.load($('solutionContent'), async () => {
                const response = await fetch(`${API}/practice/questions/${encodeURIComponent(question.id)}/solution?environment=${environment.get()}`);
                if (!response.ok) throw new Error(`Status ${response.status}`);
                return (await response.json()).solution;
            });
        }
        // It opens below the buttons, which can be the end of the screen
        if ($('solution').getBoundingClientRect().top > window.innerHeight * 0.6) $('solution').scrollIntoView();
    }
})();
