/**
 * Practice page: the list of questions, and one question's own view at /practice?question=<id>
 */
(function() {
    const API = '/facilitator/api/v1';
    const LEVELS = ['Easy', 'Medium', 'Hard'];
    const FILTERS = ['category', 'topic', 'difficulty', 'status'];
    
    const $ = id => document.getElementById(id);
    const list = $('questionList');
    const search = $('questionSearch');
    const siteTitle = document.title;
    
    let questions = [];
    let solved = window.ckbProgress.solved();
    let daily = null;
    let month = ''; // The month in the calendar, like "2026-12"
    
    function el(tag, className, text) {
        const node = document.createElement(tag);
        if (className) node.className = className;
        if (text !== undefined) node.textContent = text;
        return node;
    }
    
    const linkTo = question => `/practice?question=${encodeURIComponent(question.id)}`;
    const count = number => `${number} question${number === 1 ? '' : 's'}`;
    
    window.ckbSession.showBar().then(session => {
        if (session?.info?.practice) {
            $('replaceHint').textContent = `This replaces the question you have open: ${session.info.name}.`;
        }
    });
    loadQuestions();
    window.ckbDaily.watch(showDaily, text => { $('dailyTimeLeft').textContent = text; });
    
    async function loadQuestions() {
        list.replaceChildren(el('li', 'grid-note', 'Loading questions...'));
        try {
            const [response] = await Promise.all([fetch(`${API}/practice/questions`), window.ckbProgress.ready]);
            if (!response.ok) throw new Error(`Status ${response.status}`);
            questions = await response.json();
        } catch (error) {
            console.error('Error loading questions:', error);
            const retry = el('button', 'btn btn-secondary', 'Try again');
            retry.addEventListener('click', loadQuestions);
            const note = el('li', 'grid-note', 'The questions could not be loaded.');
            note.append(el('br'), retry);
            list.replaceChildren(note);
            return;
        }
        fillFilter('category', [...new Set(questions.map(question => question.category))]);
        fillFilter('topic', [...new Set(questions.map(question => question.topic))].sort());
        fillFilter('difficulty', LEVELS);
        render();
    }
    
    function fillFilter(name, values) {
        values.forEach(value => $(`${name}Filter`).append(new Option(value, value)));
        // Filters are part of the address, so a filtered list can be shared
        $(`${name}Filter`).value = new URLSearchParams(window.location.search).get(name) || '';
        if ($(`${name}Filter`).selectedIndex < 0) $(`${name}Filter`).value = '';
    }
    
    // Show the view that matches the address
    function render() {
        solved = window.ckbProgress.solved();
        const params = new URLSearchParams(window.location.search);
        const id = params.get('question');
        const question = questions.find(candidate => candidate.id === id);
        $('listView').hidden = Boolean(question);
        $('questionView').hidden = !question;
        document.title = question ? `${question.title} | CK-B` : siteTitle;
        if (question) renderQuestion(question);
        else renderList();
    }
    
    window.addEventListener('popstate', render);
    
    function open(address) {
        history.pushState(null, '', address);
        render();
        window.scrollTo(0, 0);
    }
    
    // Follow links between the views without loading the page again
    document.addEventListener('click', event => {
        const link = event.target.closest('a[data-view]');
        if (!link || event.ctrlKey || event.metaKey || event.shiftKey || event.button !== 0) return;
        event.preventDefault();
        open(link.getAttribute('href'));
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
        node.setAttribute('aria-label', `${formatDate(date, { month: 'long', day: 'numeric' })}: ${day.title}, ${day.category}, ${day.difficulty}, ${STATE_TEXT[state]}`);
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
    $('skipDaily').addEventListener('click', () => search.focus());
    
    // Phones show the calendar only when asked, so the questions stay in reach
    $('calendarToggle').addEventListener('click', () => {
        const isOpen = $('dailyPanel').classList.toggle('is-open');
        $('calendarToggle').setAttribute('aria-expanded', isOpen);
    });
    
    // --- List ---
    
    function visibleQuestions() {
        const words = search.value.toLowerCase().split(/\s+/).filter(Boolean);
        const status = $('statusFilter').value;
        return questions.filter(question => {
            const text = `${question.title} ${question.question} ${question.concepts.join(' ')} ${question.topic} ${question.category}`.toLowerCase();
            return ['category', 'topic', 'difficulty'].every(name => !$(`${name}Filter`).value || question[name] === $(`${name}Filter`).value)
                && (!status || (status === 'solved') === solved.has(question.id))
                && words.every(word => text.includes(word));
        });
    }
    
    function renderList() {
        const matches = visibleQuestions();
        const solvedCount = questions.filter(question => solved.has(question.id)).length;
        $('progressText').textContent = `${solvedCount} of ${questions.length} solved`;
        $('progressMeter').max = questions.length;
        $('progressMeter').value = solvedCount;
        $('progressHint').hidden = window.ckbProgress.isSaved();
        $('resultCount').textContent = count(matches.length);
        
        if (matches.length === 0) {
            const reset = el('button', 'btn btn-secondary', 'Clear filters');
            reset.addEventListener('click', () => {
                search.value = '';
                FILTERS.forEach(name => { $(`${name}Filter`).value = ''; });
                applyFilters();
            });
            const note = el('li', 'grid-note', 'No questions match these filters.');
            note.append(el('br'), reset);
            list.replaceChildren(note);
            return;
        }
        list.replaceChildren(...matches.map(createRow));
    }
    
    function createRow(question) {
        const row = el('li', 'question-row');
        const link = el('a', 'question-link', question.title);
        link.href = linkTo(question);
        link.dataset.view = '';
        
        const main = el('div', 'question-main');
        main.append(link, el('span', 'question-topic', question.topic));
        row.append(createStatus(question), main, createCategory(question), createLevel(question.difficulty));
        return row;
    }
    
    function createStatus(question) {
        const isSolved = solved.has(question.id);
        const mark = el('span', `solved-mark${isSolved ? ' is-solved' : ''}`, isSolved ? '✓' : '');
        mark.setAttribute('role', 'img');
        mark.setAttribute('aria-label', isSolved ? 'Solved' : 'Not solved');
        return mark;
    }
    
    function createCategory(question) {
        const tag = el('span', 'cat-tag', question.category);
        tag.dataset.cat = question.category;
        return tag;
    }
    
    function createLevel(difficulty) {
        const level = el('span', 'level');
        const bars = el('span', 'level-bars');
        bars.setAttribute('aria-hidden', 'true');
        LEVELS.forEach((_, index) => bars.append(el('i', index <= LEVELS.indexOf(difficulty) ? 'on' : '')));
        level.append(bars, difficulty);
        return level;
    }
    
    function applyFilters() {
        const params = new URLSearchParams();
        FILTERS.forEach(name => {
            if ($(`${name}Filter`).value) params.set(name, $(`${name}Filter`).value);
        });
        history.replaceState(null, '', `/practice${params.size ? `?${params}` : ''}`);
        renderList();
    }
    
    FILTERS.forEach(name => $(`${name}Filter`).addEventListener('change', applyFilters));
    search.addEventListener('input', renderList);
    
    // --- One question ---
    
    function renderQuestion(question) {
        $('questionTitle').textContent = question.title;
        $('questionMeta').replaceChildren(
            createCategory(question),
            createLevel(question.difficulty),
            el('span', '', question.topic),
            el('span', '', `${question.points} points`),
            ...(daily?.question.id === question.id ? [el('span', 'daily-tag', 'Daily challenge')] : []),
            ...(solved.has(question.id) ? [el('span', 'solved-note', '✓ Solved')] : [])
        );
        $('questionText').replaceChildren(window.ckbMarkdown(question.question));
        
        $('startPracticeBtn').onclick = async event => {
            const button = event.currentTarget;
            button.disabled = true;
            await window.ckbSession.start({ name: question.title, path: '/practice', body: { questionId: question.id } });
            button.disabled = false;
        };
        $('shareQuestionBtn').onclick = () => window.ckbShare({
            title: question.title,
            text: `Can you solve this ${question.category === 'Other' ? 'Kubernetes' : question.category} question? ${question.title}`,
            url: window.location.origin + linkTo(question)
        });
        
        $('sourceNote').replaceChildren();
        if (question.source && /^https:\/\//.test(question.source.url)) {
            const link = el('a', '', question.source.name);
            link.href = question.source.url;
            link.target = '_blank';
            link.rel = 'noopener';
            $('sourceNote').append('Based on ', link, ` (${question.source.license})`);
        }
        
        const related = questions.filter(other => other.topic === question.topic && other.id !== question.id).slice(0, 5);
        $('related').hidden = related.length === 0;
        $('relatedTitle').textContent = `More on ${question.topic}`;
        $('relatedList').replaceChildren(...related.map(createRow));
    }
})();
