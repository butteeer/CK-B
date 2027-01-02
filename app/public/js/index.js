/**
 * Home page: exam list and exam details. Starting an exam is in session.js
 */
(function() {
    const API = '/facilitator/api/v1';
    
    const { LEVELS, el, count, formatMinutes, createLevel, createCategory, categoryName, categoryTitle, sortCategories, isPhone } = window.ckbUi;
    const $ = id => document.getElementById(id);
    const examGrid = $('examGrid');
    const categoryChips = $('categoryChips');
    const examSearch = $('examSearch');
    const examDialog = $('examDialog');
    
    let labs = [];
    let activeCategory = '';
    let selectedLab = null;
    let session = null;
    let activity = null; // From history.js
    let activityKind = '';
    
    window.ckbSession.watch(changed => {
        session = changed;
        if (labs.length > 0) renderLabs();
        if (examDialog.open) renderExamActions();
    });
    window.ckbDaily.watch(renderDaily, text => { $('dailyTimeLeft').textContent = text; });
    loadLabs();
    loadActivity();
    // The browser can show an old copy of this page when someone goes back to it
    window.addEventListener('pageshow', event => { if (event.persisted) loadActivity(); });
    
    const durationOf = lab => formatMinutes(lab.examDurationInMinutes || 30);
    const difficultyOf = lab => lab.difficulty || 'Medium';
    const isSession = (lab, ...states) => session?.info?.id === lab.id && !session.info.practice && states.includes(session.status);
    const isOpenNow = lab => isSession(lab, 'READY', 'EVALUATION_FAILED');
    // The history has no exam ID, only the name
    const historyOf = lab => window.ckbProgress.exams().filter(exam => exam.name === lab.name);
    
    // --- Your activity ---
    
    async function loadActivity() {
        try {
            activity = await window.ckbHistory.load();
        } catch (error) {
            console.error('Error loading the activity:', error);
            const retry = el('button', 'btn btn-secondary', 'Try again');
            retry.type = 'button';
            // The account is only loaded once for a page
            retry.addEventListener('click', () => window.location.reload());
            const panel = createPanel('Your activity');
            panel.classList.add('panel-wide');
            panel.append(el('p', 'activity-note', "Your activity can't be loaded right now."), retry);
            $('activity').replaceChildren(panel);
            return;
        }
        if (activity.rows.length === 0) renderFirstSteps();
        else renderActivity();
    }
    
    /** A box like on the profile page, with an optional link beside its title */
    function createPanel(title, link) {
        const panel = el('section', 'panel');
        const head = el('div', 'panel-head');
        const heading = el('h2', '', title);
        heading.id = `panel-${title.toLowerCase().replace(/\W+/g, '-')}`;
        panel.setAttribute('aria-labelledby', heading.id);
        head.append(heading, ...(link ? [link] : []));
        panel.append(head);
        return panel;
    }
    
    function createLink(text, href) {
        const link = el('a', '', text);
        link.href = href;
        return link;
    }
    
    function renderActivity() {
        $('activity').replaceChildren(createProgress(), createResults());
        renderLatest();
    }
    
    function createProgress() {
        const { totals, days } = activity;
        const ring = el('div', 'solved-ring');
        ring.style.setProperty('--part', `${(totals.solved / totals.questions) * 100}%`);
        ring.append(el('strong', '', totals.solved), el('span', '', `of ${totals.questions} solved`));
        const facts = el('dl', 'facts');
        facts.append(...[['Answers checked', totals.checks], ['Exams finished', totals.exams], ['Days practiced', days.size]].map(([name, number]) => {
            const fact = el('div');
            fact.append(el('dt', '', name), el('dd', '', number));
            return fact;
        }));
        const top = el('div', 'progress-top');
        top.append(ring, facts);
        
        const legend = el('p', 'calendar-legend', 'Less ');
        legend.setAttribute('aria-hidden', 'true');
        legend.append(...[0, 1, 2, 3, 4].map(level => {
            const step = el('i');
            step.dataset.level = level;
            return step;
        }), ' More');
        const foot = el('div', 'progress-foot');
        foot.append(el('p', '', 'Your active days'), legend);
        const weeks = el('div', 'progress-days');
        weeks.append(window.ckbHistory.createCalendar(days, 31), foot);
        
        const panel = createPanel('Your progress');
        panel.append(top, weeks);
        return panel;
    }
    
    function createResults() {
        const tabs = el('div', 'switch activity-tabs');
        tabs.setAttribute('role', 'group');
        tabs.setAttribute('aria-label', 'Result');
        tabs.append(...['', 'solved', 'open', 'exams'].map(kind => {
            const button = el('button', '', window.ckbHistory.KINDS[kind].name);
            button.type = 'button';
            button.dataset.kind = kind;
            return button;
        }));
        tabs.addEventListener('click', event => {
            const button = event.target.closest('button');
            if (!button) return;
            activityKind = button.dataset.kind;
            renderLatest();
        });
        
        const list = el('ul', 'history-list');
        list.id = 'latest';
        const panel = createPanel('Latest results', createLink('Search your history', '/history'));
        panel.append(tabs, list);
        if (!activity.user) {
            const foot = el('p', 'activity-foot', 'Saved only in this browser. ');
            foot.append(createLink('Sign up to keep it', '/signup?next=/'));
            panel.append(foot);
        }
        return panel;
    }
    
    function renderLatest() {
        const { KINDS, createRow } = window.ckbHistory;
        $('activity').querySelectorAll('.activity-tabs button').forEach(button => button.setAttribute('aria-pressed', button.dataset.kind === activityKind));
        // Here a question is only shown once, with its latest day
        const seen = new Set();
        const latest = activity.rows.filter(row => KINDS[activityKind].has(row) && !seen.has(row.id) && seen.add(row.id)).slice(0, 3);
        $('latest').replaceChildren(...latest.map(row => createRow(row, { when: formatAgo(row), isShort: true })));
        if (latest.length === 0) $('latest').append(el('li', 'activity-note', { solved: 'No solved questions yet.', open: 'Nothing left to fix. Well done.', exams: 'No finished exams yet.' }[activityKind] || 'Your next result shows up here.'));
    }
    
    /** When something was done, like "5 min ago", "Yesterday" or "Dec 12" */
    function formatAgo({ at, day }) {
        const { dayOf, shiftDay } = window.ckbHistory;
        const today = dayOf(Date.now());
        const minutes = Math.max(0, Math.round((Date.now() - new Date(at)) / 60000));
        if (minutes < 1) return 'Just now';
        if (minutes < 60) return `${minutes} min ago`;
        if (day === today) return `${Math.round(minutes / 60)} h ago`;
        if (day === shiftDay(today, -1)) return 'Yesterday';
        if (day > shiftDay(today, -7)) return new Date(at).toLocaleDateString('en', { weekday: 'long' });
        return new Date(at).toLocaleDateString('en', { month: 'short', day: 'numeric', ...(day.slice(0, 4) === today.slice(0, 4) ? {} : { year: 'numeric' }) });
    }
    
    // Without a history, say what will be here and how to get it
    function renderFirstSteps() {
        const steps = el('ol', 'activity-steps');
        steps.append(...[
            ['Pick a question', 'By subject, topic and difficulty'],
            ['Solve it on the live cluster', 'In a real terminal, without a time limit'],
            ['Check it as often as you like', 'See what passed and what to fix']
        ].map(([title, text]) => {
            const step = el('li');
            const main = el('div');
            main.append(el('strong', '', title), el('span', '', text));
            step.append(main);
            return step;
        }));
        const link = el('a', 'btn btn-secondary', 'Start with an easy question');
        link.href = '/practice?difficulty=Easy';
        const panel = createPanel('Your activity');
        panel.classList.add('panel-wide');
        panel.append(el('p', 'activity-note', `Your results and your active days will show up here${activity.user ? '' : ', even without an account'}.`), steps, link);
        $('activity').replaceChildren(panel);
    }
    
    // --- Daily challenge ---
    
    function renderDaily(daily) {
        $('dailyWeek').hidden = !daily;
        $('dailyAction').hidden = !daily;
        $('dailyDate').hidden = !daily;
        $('dailyQuestion').classList.toggle('is-note', !daily);
        if (!daily) {
            // Keep the place of the band, so that the page below doesn't jump
            $('dailyCard').dataset.state = 'failed';
            $('dailyTitle').textContent = 'Daily challenge';
            $('dailyQuestion').textContent = "Today's challenge can't be loaded right now.";
            $('dailyMeta').replaceChildren();
            $('dailyHint').hidden = true;
            return;
        }
        const { today, question, completed, streak } = daily;
        const state = window.ckbDaily.stateOf(daily, today, question.id);
        
        // It only stands out while there is something left to do
        $('dailyCard').dataset.state = state === 'completed' ? 'completed' : 'open';
        $('dailyTitle').textContent = state === 'completed' ? '✓ Daily challenge completed' : 'Daily challenge';
        $('dailyMonth').textContent = window.ckbDaily.formatDate(today, { month: 'short' });
        $('dailyDay').textContent = window.ckbDaily.formatDate(today, { day: 'numeric' });
        $('dailyQuestion').textContent = question.title;
        $('dailyMeta').replaceChildren(createCategory(question), createLevel(question.difficulty), el('span', '', question.topic));
        // Solving it on another day doesn't count, so say what is left to do
        $('dailyHint').hidden = state !== 'solved';
        $('dailyHint').textContent = 'You solved this question before. Solve it again today to complete the challenge.';
        
        $('weekMarks').replaceChildren(...[6, 5, 4, 3, 2, 1, 0].map(ago => createDayMark(daily, window.ckbDaily.shiftDay(today, -ago))));
        $('dailyStreak').textContent = window.ckbDaily.formatStreak(streak);
        $('dailyLink').href = `/practice?question=${encodeURIComponent(question.id)}`;
        $('dailyLink').textContent = completed.has(today) ? 'Open the question' : "Solve today's challenge";
    }
    
    function createDayMark(daily, date) {
        const { formatDate, stateOf, STATE_TEXT } = window.ckbDaily;
        const day = daily.days.find(candidate => candidate.date === date);
        const state = stateOf(daily, date, day?.id);
        
        const letter = el('span', '', formatDate(date, { weekday: 'narrow' }));
        letter.setAttribute('aria-hidden', 'true');
        const mark = el('span', 'day-mark');
        mark.dataset.state = state;
        mark.setAttribute('aria-hidden', 'true');
        const label = `${formatDate(date, { weekday: 'long', month: 'long', day: 'numeric' })}: ${day || state ? STATE_TEXT[state] : 'no challenge'}`;
        const item = el('li', date === daily.today ? 'is-today' : '');
        item.title = label;
        item.append(letter, mark, el('span', 'visually-hidden', label));
        return item;
    }
    
    // --- Exam list ---
    
    async function loadLabs() {
        showGridNote('Loading exams...');
        try {
            const [response] = await Promise.all([fetch(`${API}/assements/`), window.ckbProgress.ready]);
            if (!response.ok) throw new Error(`Status ${response.status}`);
            labs = await response.json();
        } catch (error) {
            console.error('Error loading exams:', error);
            showGridNote('The exams could not be loaded.', 'Try again', loadLabs);
            return;
        }
        // The certifications together, and the easiest exam first
        const categories = sortCategories(labs);
        labs.sort((a, b) => categories.indexOf(a.category) - categories.indexOf(b.category)
            || LEVELS.indexOf(difficultyOf(a)) - LEVELS.indexOf(difficultyOf(b))
            || a.name.localeCompare(b.name));
        renderChips();
        renderLabs();
        
        // Open the exam from a shared link
        const sharedId = new URLSearchParams(window.location.search).get('lab');
        const sharedLab = labs.find(lab => lab.id === sharedId);
        if (sharedLab) openLab(sharedLab);
    }
    
    function showGridNote(message, buttonText, onClick) {
        const note = el('div', 'grid-note', message);
        if (buttonText) {
            const button = el('button', 'btn btn-secondary', buttonText);
            button.type = 'button';
            button.addEventListener('click', onClick);
            note.append(el('br'), button);
        }
        examGrid.replaceChildren(note);
    }
    
    function renderChips() {
        const createChip = (category, name, number) => {
            const chip = el('button', 'chip', `${name} (${number})`);
            chip.type = 'button';
            chip.setAttribute('aria-pressed', category === activeCategory);
            chip.addEventListener('click', () => {
                activeCategory = category;
                [...categoryChips.children].forEach(other => other.setAttribute('aria-pressed', other === chip));
                renderLabs();
            });
            return chip;
        };
        categoryChips.replaceChildren(
            createChip('', 'All', labs.length),
            ...sortCategories(labs).map(category => createChip(category, categoryTitle(category, labs), labs.filter(lab => lab.category === category).length))
        );
    }
    
    function renderLabs() {
        const words = examSearch.value.toLowerCase().split(/\s+/).filter(Boolean);
        const matches = labs.filter(lab => {
            const text = `${lab.name} ${lab.description} ${lab.category} ${difficultyOf(lab)}`.toLowerCase();
            return (!activeCategory || lab.category === activeCategory) && words.every(word => text.includes(word));
        });
        $('examCount').textContent = `${count(matches.length, 'exam')} shown`;
        
        if (matches.length === 0) {
            showGridNote('No exams match your search.', 'Show all exams', () => {
                examSearch.value = '';
                activeCategory = '';
                renderChips();
                renderLabs();
                examSearch.focus();
            });
            return;
        }
        examGrid.replaceChildren(...matches.map(createCard));
    }
    
    function createCard(lab) {
        const card = el('article', 'exam-card');
        card.dataset.cat = lab.category;
        
        const cover = el('div', 'exam-cover');
        cover.append(el('span', 'exam-code', categoryName(lab)));
        if (isOpenNow(lab)) cover.append(el('span', 'exam-tag', 'Open now'));
        
        const openBtn = el('button', '', lab.name);
        openBtn.type = 'button';
        openBtn.setAttribute('aria-haspopup', 'dialog');
        openBtn.addEventListener('click', () => openLab(lab));
        const title = el('h3');
        title.append(openBtn);
        
        const meta = el('div', 'exam-meta');
        meta.append(createLevel(difficultyOf(lab)));
        if (lab.questionCount) meta.append(el('span', '', count(lab.questionCount, 'question')));
        meta.append(el('span', '', durationOf(lab)));
        
        const body = el('div', 'exam-card-body');
        body.append(title, el('p', '', lab.description || 'No description yet.'));
        const scores = historyOf(lab).map(exam => exam.percent);
        if (scores.length > 0) {
            body.append(el('p', 'exam-best', `Your best score: ${Math.max(...scores)}%${scores.length > 1 ? `, taken ${scores.length} times` : ''}`));
        }
        body.append(meta);
        card.append(cover, body);
        return card;
    }
    
    examSearch.addEventListener('input', renderLabs);
    
    // --- Exam details ---
    
    function openLab(lab) {
        selectedLab = lab;
        examDialog.dataset.cat = lab.category;
        $('examCode').textContent = categoryName(lab);
        $('examTitle').textContent = lab.name;
        $('examDescription').textContent = lab.description || 'No description yet.';
        $('noTimeLimit').checked = false;
        showTimeLimit();
        $('examQuestions').textContent = lab.questionCount || 'Unknown';
        $('examDifficulty').replaceChildren(createLevel(difficultyOf(lab)));
        $('examSetup').textContent = lab.warmUpTimeInSeconds ? `About ${Math.ceil(lab.warmUpTimeInSeconds / 60)} min` : 'A few minutes';
        
        const scores = historyOf(lab);
        const formatDay = at => new Date(at).toLocaleDateString('en', { month: 'short', day: 'numeric' });
        $('examHistory').hidden = scores.length === 0;
        $('examHistory').textContent = `Your last scores: ${scores.slice(-3).reverse().map(exam => `${exam.percent}% on ${formatDay(exam.at)}`).join(', ')}`;
        
        renderExamActions();
        window.history.replaceState(null, '', `/?lab=${encodeURIComponent(lab.id)}`);
        examDialog.showModal();
    }
    
    // Also runs when the session changes while the details are open
    function renderExamActions() {
        const onPhone = isPhone();
        $('phoneNote').hidden = !onPhone;
        $('startExamBtn').textContent = isOpenNow(selectedLab)
            ? 'Go to open exam'
            : isSession(selectedLab, 'CREATED', 'PREPARING') ? 'Show progress' : onPhone ? 'Start anyway' : 'Start exam';
        $('startExamBtn').className = `btn ${onPhone ? 'btn-secondary' : 'btn-primary'}`;
        $('shareExamBtn').textContent = onPhone ? 'Send the link to my computer' : 'Share';
        $('shareExamBtn').className = `btn ${onPhone ? 'btn-primary' : 'btn-secondary'}`;
        // What helps most comes first. Moving a button takes its focus away, so only when needed.
        const first = onPhone ? $('shareExamBtn') : $('startExamBtn');
        if (first !== $('examActions').firstElementChild) $('examActions').prepend(first);
    }
    
    function showTimeLimit() {
        $('examTime').textContent = $('noTimeLimit').checked ? 'No limit' : durationOf(selectedLab);
    }
    
    $('noTimeLimit').addEventListener('change', showTimeLimit);
    
    $('closeExamBtn').addEventListener('click', () => examDialog.close());
    examDialog.addEventListener('click', event => {
        if (event.target === examDialog) examDialog.close(); // Outside of its content
    });
    examDialog.addEventListener('close', () => window.history.replaceState(null, '', '/'));
    
    $('shareExamBtn').addEventListener('click', () => window.ckbShare({
        title: selectedLab.name,
        text: isPhone() ? '' : `${selectedLab.name}: a hands-on practice exam with ${durationOf(selectedLab)} on the clock`,
        url: `${window.location.origin}/?lab=${encodeURIComponent(selectedLab.id)}`
    }));
    
    $('startExamBtn').addEventListener('click', () => {
        examDialog.close();
        if (isOpenNow(selectedLab)) {
            window.location.href = `/exam.html?id=${session.id}`;
            return;
        }
        const body = { ...selectedLab, noTimeLimit: $('noTimeLimit').checked };
        window.ckbSession.start({ name: selectedLab.name, path: '/exams/', body });
    });
})();
