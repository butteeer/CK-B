/**
 * Daily Challenge: today's question, the days before it, and the streak.
 * Days are UTC dates like "2026-12-30". Needs account.js and progress.js.
 */
window.ckbDaily = (function() {
    const DAY_MS = 24 * 60 * 60 * 1000;
    const RETRY_MS = 60 * 1000;
    const TICK_MS = 15 * 1000;
    const STALE_MS = 30 * 1000;
    const TIMEOUT_MS = 8 * 1000; // The server gives no answer at all while its database is down
    
    const shiftDay = (date, offset) => new Date(Date.parse(date) + offset * DAY_MS).toISOString().slice(0, 10);
    const count = (number, word) => `${number} ${word}${number === 1 ? '' : 's'}`;
    
    /** The days whose own question got full points on that same day, from the checks saved in this browser */
    function completedInBrowser(days, checks) {
        const full = new Set(checks
            .filter(check => check.possible > 0 && check.score === check.possible)
            .map(check => `${String(check.at).slice(0, 10)} ${check.id}`));
        return days.filter(day => full.has(`${day.date} ${day.id}`)).map(day => day.date);
    }
    
    /** Completed days in a row. The current streak can end yesterday, because today isn't over yet. */
    function getStreak(completed, today) {
        let longest = 0;
        completed.forEach(date => {
            if (completed.has(shiftDay(date, -1))) return; // Not the first day of its streak
            let length = 1;
            while (completed.has(shiftDay(date, length))) length += 1;
            longest = Math.max(longest, length);
        });
        
        let current = 0;
        let date = completed.has(today) ? today : shiftDay(today, -1);
        while (completed.has(date)) {
            current += 1;
            date = shiftDay(date, -1);
        }
        return { current, longest };
    }
    
    /**
     * @returns {Promise<Object>} { today, nextAt, question, days, completed, solved, streak: { current, longest } }
     *   completed: Set of dates, also of days that are missing in `days` because their question
     *   was removed. solved: Set of question IDs, solved on any day.
     */
    async function load() {
        const request = fetch('/facilitator/api/v1/daily', { signal: AbortSignal.timeout(TIMEOUT_MS) });
        const [response] = await Promise.all([request, window.ckbProgress.ready]);
        if (!response.ok) throw new Error(`Status ${response.status}`);
        const { today, nextAt, question, days, completed } = await response.json();
        const done = new Set(completed || completedInBrowser(days, window.ckbProgress.checksInBrowser()));
        // The server decides when the day ends, and the clock of this device can be wrong
        const clockOffset = (Date.parse(response.headers.get('Date')) || Date.now()) - Date.now();
        return { today, nextAt, question, days, completed: done, solved: window.ckbProgress.solved(), streak: getStreak(done, today), clockOffset };
    }
    
    const msLeft = ({ nextAt, clockOffset }) => Date.parse(nextAt) - Date.now() - clockOffset;
    
    /**
     * Load the challenge, and load it again when a new day starts or someone comes back to the page
     * @param {Function} show - Called with the result of load() when something in it changed, or
     *   with null when there is no challenge to show
     * @param {Function} [showTimeLeft] - Called with a text like "5 h 12 min", and again when it changes
     * @returns {Function} Loads it again right away
     */
    function watch(show, showTimeLeft = () => {}) {
        let timer = null;
        let latest = 0;
        let startedAt = 0;
        let reloadAt = 0;
        let daily = null;
        let shown = '';
        
        async function update() {
            clearTimeout(timer);
            latest += 1;
            const request = latest;
            startedAt = Date.now();
            let loaded = null;
            try {
                loaded = await load();
            } catch (error) {
                console.error('Error loading the daily challenge:', error);
            }
            if (request !== latest) return; // A newer request is on its way
            
            // A challenge that still has time left stays when it can't be loaded again
            const keeps = !loaded && daily && msLeft(daily) > 0;
            if (!keeps) daily = loaded;
            // Showing the same again would only take away the focus
            if (contentOf(daily) !== shown) show(daily);
            shown = contentOf(daily);
            
            const left = daily ? msLeft(daily) : 0;
            const wait = loaded ? left : Math.min(left, RETRY_MS);
            reloadAt = Date.now() + (wait > 0 ? wait : RETRY_MS);
            tick();
        }
        
        // Short steps, because a long timer runs late when the device was asleep
        function tick() {
            const wait = reloadAt - Date.now();
            if (wait <= 0) {
                update();
                return;
            }
            if (daily) showTimeLeft(formatTimeLeft(Math.max(0, msLeft(daily))));
            timer = setTimeout(tick, Math.min(wait + 1000, TICK_MS));
        }
        
        // The question may have been solved in another tab
        document.addEventListener('visibilitychange', () => {
            if (document.visibilityState === 'visible' && Date.now() - startedAt > STALE_MS) update();
        });
        
        update();
        return update;
    }
    
    // What the pages show, as a text to compare. null when there is no challenge.
    const contentOf = daily => daily && JSON.stringify([daily.today, daily.question, daily.days, [...daily.completed], [...daily.solved]]);
    
    function formatTimeLeft(ms) {
        const minutes = Math.ceil(ms / 60000);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? `${hours} h ${minutes % 60} min` : `${minutes} min`;
    }
    
    /** How far someone is with the challenge of a day: "completed", "solved" (not on its own day) or "" */
    function stateOf(daily, date, questionId) {
        if (daily.completed.has(date)) return 'completed';
        return daily.solved.has(questionId) ? 'solved' : '';
    }
    
    return {
        load,
        watch,
        stateOf,
        shiftDay,
        STATE_TEXT: { completed: 'completed', solved: 'solved on another day', '': 'not solved' },
        formatDate: (date, options) => new Date(date).toLocaleDateString('en', { timeZone: 'UTC', ...options }),
        formatStreak: ({ current }) => (current > 0 ? `Current streak: ${count(current, 'day')}` : 'No current streak')
    };
})();
