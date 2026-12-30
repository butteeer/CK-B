/**
 * Profile page: activity calendar, progress and exam scores of the logged-in user
 */
(function() {
    const DAY_MS = 24 * 60 * 60 * 1000;
    const WEEKS = 53;
    
    const { el, count, ask, tell } = window.ckbUi;
    const $ = id => document.getElementById(id);
    const formatDate = (date, options) => new Date(date).toLocaleDateString('en', options);
    const formatWhen = at => new Date(at).toLocaleString('en', { dateStyle: 'medium', timeStyle: 'short' });
    
    load();
    const reloadDaily = window.ckbDaily.watch(renderDaily);
    
    async function load() {
        $('profileNote').textContent = 'Loading your profile...';
        try {
            const timeZone = Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
            const response = await fetch(`/facilitator/api/v1/account/profile?timeZone=${encodeURIComponent(timeZone)}`);
            if (response.status === 401) {
                window.location.replace('/login?next=/profile');
                return;
            }
            if (!response.ok) throw new Error(`Status ${response.status}`);
            render(await response.json());
        } catch (error) {
            console.error('Error loading the profile:', error);
            const retry = el('button', 'btn btn-secondary', 'Try again');
            retry.addEventListener('click', load);
            $('profileNote').replaceChildren('Your profile could not be loaded.', retry);
        }
    }
    
    function render(profile) {
        document.title = `${profile.user.username} | CK-B`;
        $('profileName').textContent = profile.user.username;
        $('profileSince').textContent = `Joined ${formatDate(profile.user.createdAt, { month: 'long', day: 'numeric', year: 'numeric' })}`;
        
        $('profileNote').hidden = true;
        $('profileContent').hidden = false;
        
        renderImport();
        const { solved, checks, exams } = profile.totals;
        $('firstPanel').hidden = solved + checks + exams > 0 || !$('importPanel').hidden;
        renderCalendar(profile);
        $('currentStreak').textContent = count(profile.streak.current, 'day');
        $('longestStreak').textContent = count(profile.streak.longest, 'day');
        $('activeDays').textContent = profile.activeDays;
        $('totalChecks').textContent = profile.totals.checks;
        
        $('solvedSummary').textContent = `${profile.totals.solved} of ${profile.totals.questions} questions`;
        $('categoryMeters').replaceChildren(...profile.categories.map(group => createMeter(group, 'category')));
        $('topicMeters').replaceChildren(...profile.topics.map(group => createMeter(group, 'topic')));
        renderExams(profile.exams);
        renderRecent(profile.recent);
    }
    
    // --- History that is only in this browser ---
    
    function renderImport() {
        const history = window.ckbProgress.describeBrowser();
        $('importPanel').hidden = !history;
        $('importText').textContent = `This browser also has ${history}, saved without an account.`;
    }
    
    $('importBtn').addEventListener('click', async event => {
        const button = event.currentTarget;
        button.disabled = true;
        try {
            await window.ckbProgress.importBrowser();
            reloadDaily();
            await load();
        } catch (error) {
            console.error('Error adding the history:', error);
            $('importText').textContent = 'This could not be added. Please try again.';
        }
        button.disabled = false;
    });
    
    $('discardBtn').addEventListener('click', async () => {
        const isSure = await ask({
            title: 'Delete this history?',
            text: `${window.ckbProgress.describeBrowser()}, saved only in this browser, will be deleted. This can't be undone.`,
            action: 'Delete history',
            danger: true
        });
        if (!isSure) return;
        window.ckbProgress.clearBrowser();
        renderImport();
    });
    
    // --- Calendar ---
    
    const totalOf = day => (day ? day.checks + day.exams : 0);
    
    function levelOf(total) {
        if (total === 0) return 0;
        if (total <= 2) return 1;
        if (total <= 5) return 2;
        if (total <= 9) return 3;
        return 4;
    }
    
    function describe(day) {
        if (!day) return 'No activity';
        return [
            day.checks && count(day.checks, 'answer') + ' checked',
            day.solved && count(day.solved, 'question') + ' solved',
            day.exams && count(day.exams, 'exam') + ' finished'
        ].filter(Boolean).join('\n');
    }
    
    function renderCalendar({ days, today }) {
        // Dates are handled in UTC here, the server already sorted everything into local days
        const end = Date.parse(today);
        const weekStart = end - new Date(end).getUTCDay() * DAY_MS;
        const first = weekStart - (WEEKS - 1) * 7 * DAY_MS;
        const dateAt = (week, weekday) => new Date(first + (week * 7 + weekday) * DAY_MS);
        
        const months = el('tr');
        months.append(el('td', 'corner'));
        for (let week = 0; week < WEEKS;) {
            const month = dateAt(week, 0).getUTCMonth();
            let span = 1;
            while (week + span < WEEKS && dateAt(week + span, 0).getUTCMonth() === month) span += 1;
            // A label needs about three columns
            const label = el('th', '', span >= 3 ? formatDate(dateAt(week, 0), { month: 'short', timeZone: 'UTC' }) : '');
            label.colSpan = span;
            label.scope = 'colgroup';
            months.append(label);
            week += span;
        }
        const head = el('thead');
        head.append(months);
        
        const body = el('tbody');
        let total = 0;
        for (let weekday = 0; weekday < 7; weekday += 1) {
            const row = el('tr');
            const name = el('th', '', weekday % 2 ? formatDate(dateAt(0, weekday), { weekday: 'short', timeZone: 'UTC' }) : '');
            name.scope = 'row';
            row.append(name);
            for (let week = 0; week < WEEKS; week += 1) {
                const cell = el('td');
                const date = dateAt(week, weekday);
                if (date.getTime() <= end) {
                    const day = days[date.toISOString().slice(0, 10)];
                    const label = formatDate(date, { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC' });
                    total += totalOf(day);
                    cell.dataset.level = levelOf(totalOf(day));
                    cell.dataset.tip = `${label}\n${describe(day)}`;
                    cell.setAttribute('aria-label', cell.dataset.tip.replace(/\n/g, ', '));
                }
                row.append(cell);
            }
            body.append(row);
        }
        $('calendar').replaceChildren(head, body);
        $('activitySummary').textContent = total === 0
            ? 'Nothing yet. Check an answer to fill your first day.'
            : `${count(total, 'activity').replace('activitys', 'activities')} in the last year`;
        // On small screens, start with the most recent weeks
        $('calendarScroll').scrollLeft = $('calendarScroll').scrollWidth;
    }
    
    function showTip(event) {
        const tip = $('calendarTip');
        const cell = event.target.closest('td[data-tip]');
        tip.hidden = !cell;
        if (!cell) return;
        tip.textContent = cell.dataset.tip;
        const box = cell.getBoundingClientRect();
        const left = box.left + box.width / 2 - tip.offsetWidth / 2;
        tip.style.left = `${Math.max(8, Math.min(left, document.documentElement.clientWidth - tip.offsetWidth - 8))}px`;
        tip.style.top = `${box.top - tip.offsetHeight - 8}px`;
    }
    
    $('calendar').addEventListener('pointerover', showTip);
    $('calendar').addEventListener('click', showTip);
    $('calendar').addEventListener('pointerleave', () => { $('calendarTip').hidden = true; });
    $('calendarScroll').addEventListener('scroll', () => { $('calendarTip').hidden = true; });
    window.addEventListener('scroll', () => { $('calendarTip').hidden = true; });
    
    // --- Daily challenge ---
    
    function renderDaily(daily) {
        $('dailyPanel').hidden = !daily;
        if (!daily) return;
        const link = el('a', '', daily.question.title);
        link.href = `/practice?question=${encodeURIComponent(daily.question.id)}`;
        $('dailySummary').replaceChildren(daily.completed.has(daily.today) ? 'Completed today: ' : 'Today: ', link);
        $('dailyCurrent').textContent = count(daily.streak.current, 'day');
        $('dailyLongest').textContent = count(daily.streak.longest, 'day');
        $('dailyCompleted').textContent = daily.completed.size;
        // The activity calendar uses local days, so its streak can be a different one
        const time = new Date(daily.nextAt).toLocaleTimeString('en', { hour: '2-digit', minute: '2-digit', hourCycle: 'h23' });
        $('dailyNote').textContent = `A new challenge starts at 00:00 UTC, which is ${time === '00:00' ? 'also ' : ''}${time} for you. These streaks count UTC days.`;
    }
    
    // --- Progress ---
    
    function createBar(percent) {
        const bar = el('div', 'bar');
        const fill = el('i');
        fill.style.width = `${percent}%`;
        bar.append(fill);
        return bar;
    }
    
    function createMeter({ name, solved, total }, filter) {
        const link = el('a');
        link.href = `/practice?${filter}=${encodeURIComponent(name)}&status=unsolved`;
        // "Other" doesn't say what it is about
        const label = filter === 'category' && name === 'Other' ? 'Docker and Helm' : name;
        link.title = `Practice unsolved ${label} questions`;
        link.append(el('span', '', label), el('span', '', `${solved} of ${total}`));
        const item = el('li');
        item.append(link, createBar((solved / total) * 100));
        return item;
    }
    
    function createEmpty(before, href, linkText) {
        const item = el('li', 'empty', `${before} `);
        const link = el('a', '', linkText);
        link.href = href;
        item.append(link);
        return item;
    }
    
    function renderExams(exams) {
        if (exams.length === 0) {
            $('examScores').replaceChildren(createEmpty('No finished exams yet.', '/#exams', 'Browse exams'));
            return;
        }
        $('examScores').replaceChildren(...[...exams].reverse().map(exam => {
            const line = el('div', 'score-line');
            line.append(el('strong', '', exam.name), el('span', 'score-value', `${exam.percent}%`));
            const item = el('li');
            item.append(line, el('span', 'when', `${formatWhen(exam.at)}, ${exam.score} of ${exam.possible} points`), createBar(exam.percent));
            return item;
        }));
    }
    
    function renderRecent(recent) {
        if (recent.length === 0) {
            $('recentList').replaceChildren(createEmpty('Nothing here yet.', '/practice', 'Pick a question'));
            return;
        }
        $('recentList').replaceChildren(...recent.map(entry => {
            const isExam = entry.type === 'exam';
            const title = el(entry.practice ? 'a' : 'strong', '', isExam ? entry.name : entry.title);
            if (entry.practice) title.href = `/practice?question=${encodeURIComponent(entry.id)}`;
            
            const isSolved = !isExam && entry.score === entry.possible;
            const outcome = el('span', `outcome${isSolved ? ' is-solved' : ''}`,
                isExam ? `Exam, ${entry.percent}%` : isSolved ? '✓ Solved' : `${entry.score} of ${entry.possible} points`);
            const item = el('li');
            item.append(title, outcome, el('span', 'when', formatWhen(entry.at)));
            return item;
        }));
    }
    
    // --- Log out ---
    
    $('logOutBtn').addEventListener('click', async event => {
        const button = event.currentTarget;
        button.disabled = true;
        try {
            await window.ckbAccount.post('logout');
            window.location.href = '/';
        } catch (error) {
            console.error('Error logging out:', error);
            button.disabled = false;
            tell({ title: 'You could not be logged out', text: 'Please try again in a moment.' });
        }
    });
})();
