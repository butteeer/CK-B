/**
 * What someone did, for the History page and the home page: from the account when they are
 * logged in, or else from this browser. Needs ui.js, account.js and progress.js.
 */
window.ckbHistory = (function() {
    const API = '/facilitator/api/v1';
    const DAY_MS = 24 * 60 * 60 * 1000;
    
    const { el, count, createCategory, createLevel } = window.ckbUi;
    
    async function get(path) {
        const response = await fetch(`${API}${path}`);
        if (!response.ok) throw new Error(`Status ${response.status}`);
        return response.json();
    }
    
    // Days are the days of this device, like "2026-12-30"
    function dayOf(at) {
        const date = new Date(at);
        return [date.getFullYear(), date.getMonth() + 1, date.getDate()].map(number => String(number).padStart(2, '0')).join('-');
    }
    const shiftDay = (day, offset) => new Date(Date.parse(day) + offset * DAY_MS).toISOString().slice(0, 10);
    const formatDay = (day, options) => new Date(day).toLocaleDateString('en', { ...options, timeZone: 'UTC' });
    
    /** A day as "Today", "Yesterday" or "Wednesday, December 30" */
    function describeDay(day) {
        const today = dayOf(Date.now());
        if (day === today) return 'Today';
        if (day === shiftDay(today, -1)) return 'Yesterday';
        return formatDay(day, { weekday: 'long', month: 'long', day: 'numeric', ...(day.slice(0, 4) === today.slice(0, 4) ? {} : { year: 'numeric' }) });
    }
    
    /**
     * @returns {Promise<Object>} { user, rows, days, totals: { solved, questions, checks, exams } }
     *   rows: what was done, the newest first. All tries of a question on one day are one row.
     *   days: Map of a day to its number of checks and exams
     */
    async function load() {
        const [{ user }] = await Promise.all([window.ckbAccount.ready, window.ckbProgress.ready]);
        // Nobody knows then if someone is logged in, and whose history to show
        if (window.ckbProgress.isUnavailable()) throw new Error('The account is unavailable');
        const checks = user ? (await get('/account/history')).checks : window.ckbProgress.checksInBrowser();
        const exams = window.ckbProgress.exams();
        const solved = window.ckbProgress.solved();
        if (checks.length + exams.length + solved.size === 0) return { user, rows: [], days: new Map(), totals: { solved: 0, checks: 0, exams: 0 } };
        
        const optional = (path, fallback) => get(path).catch(error => {
            // Only a few links and marks need it
            console.error(`Error loading ${path}:`, error);
            return fallback;
        });
        const [questions, labs, daily] = await Promise.all([get('/practice/questions'), optional('/assements/', []), optional('/daily', { days: [] })]);
        const byId = new Map(questions.map(question => [question.id, question]));
        const dailyKeys = new Set(daily.days.map(({ date, id }) => `${date} ${id}`));
        
        const rows = new Map();
        const days = new Map();
        const addToDay = day => days.set(day, (days.get(day) || 0) + 1);
        checks.forEach(({ at, id, score, possible }) => {
            const day = dayOf(at);
            addToDay(day);
            const isFull = possible > 0 && score === possible;
            const row = rows.get(`${day} ${id}`) || { type: 'question', id, day, tries: 0, score: -1, isDaily: false, ...describeQuestion(id, byId, labs) };
            row.at = at;
            row.tries += 1;
            // The best try of the day counts. The points of a question can change.
            if (row.score < 0 || score * row.possible > row.score * possible) Object.assign(row, { score, possible });
            row.isSolved = row.possible > 0 && row.score === row.possible;
            row.isOpen = !row.isSolved && !solved.has(id);
            row.isDaily = row.isDaily || (isFull && dailyKeys.has(`${String(at).slice(0, 10)} ${id}`));
            rows.set(`${day} ${id}`, row);
        });
        exams.forEach(({ at, name, category, percent }, index) => {
            const day = dayOf(at);
            addToDay(day);
            const lab = labs.find(candidate => candidate.name === name);
            rows.set(`exam ${index}`, { type: 'exam', id: `exam ${index}`, day, at, title: name, name, category, percent, href: lab ? `/?lab=${encodeURIComponent(lab.id)}` : '' });
        });
        return {
            user,
            rows: [...rows.values()].sort((a, b) => String(b.at).localeCompare(String(a.at))),
            days,
            totals: { solved: questions.filter(({ id }) => solved.has(id)).length, questions: questions.length, checks: checks.length, exams: exams.length }
        };
    }
    
    function describeQuestion(id, byId, labs) {
        const question = byId.get(id);
        if (question) {
            const { title, category, topic, difficulty } = question;
            return { title, category, topic, difficulty, href: `/practice?question=${encodeURIComponent(id)}` };
        }
        // Some questions are only in a full exam, and some were removed
        const lab = labs.find(candidate => id.startsWith(`${candidate.id}-`));
        return lab
            ? { title: `Question ${id.slice(lab.id.length + 1)} of ${lab.name}`, name: lab.name, category: lab.category, href: `/?lab=${encodeURIComponent(lab.id)}` }
            : { title: 'A question that was removed', href: '' };
    }
    
    /** The kinds of results to choose from */
    const KINDS = {
        '': { name: 'All', has: () => true },
        solved: { name: 'Solved', has: row => Boolean(row.isSolved) },
        open: { name: 'Not solved', has: row => Boolean(row.isOpen) },
        exams: { name: 'Exams', has: row => row.type === 'exam' },
        daily: { name: 'Daily challenge', has: row => Boolean(row.isDaily) }
    };
    
    function createMark(row) {
        const isExam = row.type === 'exam';
        const percent = isExam ? row.percent : row.possible > 0 ? Math.round((row.score / row.possible) * 100) : 0;
        const mark = el('span', 'result-mark');
        mark.dataset.kind = isExam ? 'exam' : row.isSolved ? 'solved' : row.score > 0 ? 'partial' : 'none';
        mark.style.setProperty('--part', `${percent}%`);
        mark.append(el('span', '', isExam ? percent : row.isSolved ? '✓' : `${row.score}/${row.possible}`));
        mark.setAttribute('aria-hidden', 'true'); // The text beside it says the same
        return mark;
    }
    
    /**
     * @param {Object} row - From load()
     * @param {Object} options - { when: text, isShort: leaves out the topic and the difficulty }
     */
    function createRow(row, { when, isShort }) {
        const isExam = row.type === 'exam';
        const title = el(row.href ? 'a' : 'strong', 'history-title', row.title);
        if (row.href) title.href = row.href;
        
        const result = isExam ? `${row.percent}% in a full exam`
            : row.isSolved ? 'Solved'
                : `${row.score} of ${count(row.possible, 'point')}`;
        const details = el('p', 'history-details');
        details.append(
            ...(row.category ? [createCategory(row)] : []),
            el('span', `history-result${row.isSolved ? ' is-solved' : ''}`, result),
            ...(row.tries > 1 ? [el('span', '', count(row.tries, 'try').replace('trys', 'tries'))] : []),
            ...(row.isDaily ? [el('span', 'history-daily', 'Daily challenge')] : []),
            ...(!isShort && row.topic ? [el('span', '', row.topic), createLevel(row.difficulty)] : [])
        );
        const main = el('div', 'history-main');
        main.append(title, details);
        
        const time = el('time', 'history-when', when);
        time.dateTime = row.at;
        time.title = new Date(row.at).toLocaleString('en', { dateStyle: 'medium', timeStyle: 'short' });
        const item = el('li', 'history-row');
        item.append(createMark(row), main, time);
        return item;
    }
    
    function levelOf(total) {
        if (total === 0) return 0;
        if (total <= 2) return 1;
        if (total <= 5) return 2;
        if (total <= 9) return 3;
        return 4;
    }
    
    /** The last weeks as a small calendar. A day with activity opens that day on the History page. */
    function createCalendar(days, weeks) {
        const today = dayOf(Date.now());
        const first = shiftDay(today, -new Date(today).getUTCDay() - (weeks - 1) * 7);
        const calendar = el('div', 'history-calendar');
        for (let day = first; day <= today; day = shiftDay(day, 1)) {
            const total = days.get(day) || 0;
            const cell = el(total ? 'a' : 'span');
            cell.dataset.level = levelOf(total);
            cell.title = `${formatDay(day, { dateStyle: 'medium' })}: ${total ? `${total} done` : 'nothing'}`;
            if (total) {
                cell.href = `/history?from=${day}&to=${day}`;
                cell.tabIndex = -1; // The History page has a date filter for the keyboard
            }
            calendar.append(cell);
        }
        const active = [...days.keys()].filter(day => day >= first).length;
        calendar.setAttribute('role', 'img');
        calendar.setAttribute('aria-label', `Activity in the last ${weeks} weeks: ${count(active, 'active day')}`);
        return calendar;
    }
    
    return { load, KINDS, createRow, createCalendar, describeDay, dayOf, shiftDay };
})();
