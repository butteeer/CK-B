/**
 * Remembers what someone did: in the account when they are logged in, or else in
 * this browser only. Needs account.js.
 */
window.ckbProgress = (function() {
    const KEY = 'ckb_history';
    const OLD_KEY = 'ckb_solved_questions'; // A list of question IDs, from before dates and scores were saved
    const MAX_CHECKS = 1000;
    let accountSolved = null;
    let accountExams = null;
    let isUnavailable = false;
    
    function readItem(key) {
        try {
            return JSON.parse(localStorage.getItem(key));
        } catch (error) {
            return null;
        }
    }
    
    // The history can be broken, and one bad entry must not hide the good ones
    const isObject = value => value !== null && typeof value === 'object';
    
    /** @returns {Object} { solved: { [questionId]: date or '' }, checks: [], exams: { [examId]: exam } } */
    function readBrowser() {
        const saved = readItem(KEY) || {};
        const history = {
            solved: isObject(saved.solved) ? { ...saved.solved } : {},
            checks: Array.isArray(saved.checks) ? saved.checks.filter(isObject) : [],
            exams: Object.fromEntries(Object.entries(saved.exams || {}).filter(([, exam]) => isObject(exam)))
        };
        const old = readItem(OLD_KEY);
        if (Array.isArray(old)) addSolved(history, old, '');
        return history;
    }
    
    function writeBrowser(history) {
        try {
            localStorage.setItem(KEY, JSON.stringify(history));
            localStorage.removeItem(OLD_KEY);
        } catch (error) {
            // Storage can be full or turned off. Everything else works without it.
            console.error('Error saving the history:', error);
        }
    }
    
    function clearBrowser() {
        try {
            [KEY, OLD_KEY].forEach(key => localStorage.removeItem(key));
        } catch (error) {
            console.error('Error clearing the history:', error);
        }
    }
    
    function addSolved(history, ids, at) {
        ids.forEach(id => {
            if (!(id in history.solved)) history.solved[id] = at;
        });
    }
    
    function addExam(history, { exam, solved }) {
        // Evaluating an exam again updates its score and keeps its date
        const at = history.exams[exam.id]?.at || exam.at;
        history.exams[exam.id] = { ...exam, at };
        addSolved(history, solved, exam.at);
        return history;
    }
    
    const count = (number, word) => `${number} ${word}${number === 1 ? '' : 's'}`;
    
    const solvedInBrowser = () => new Set(Object.keys(readBrowser().solved));
    const read = () => accountSolved || solvedInBrowser();

    return {
        // Wait for this before using the functions below
        ready: window.ckbAccount.ready.then(({ user, solved, exams, isUnavailable: failed }) => {
            isUnavailable = Boolean(failed);
            if (!user) return;
            accountSolved = new Set(solved);
            accountExams = exams || [];
        }),
        solved: read,
        /** The checked answers that are only saved in this browser: [{ at, id, score, possible }] */
        checksInBrowser: () => readBrowser().checks,
        /** Finished exams, the oldest first: [{ name, category, at, percent }] */
        exams: () => accountExams || Object.values(readBrowser().exams).sort((a, b) => String(a.at).localeCompare(String(b.at))),
        /**
         * The question that was checked last
         * @returns {Promise<Object|null>} { id, isSolved }
         */
        async last() {
            const { user } = await window.ckbAccount.ready;
            let checks = readBrowser().checks;
            if (user) {
                const response = await fetch('/facilitator/api/v1/account/profile');
                if (!response.ok) throw new Error(`Status ${response.status}`);
                checks = (await response.json()).recent.filter(({ type }) => type === 'check').reverse();
            }
            const check = checks[checks.length - 1];
            return check ? { id: check.id, isSolved: read().has(check.id) } : null;
        },
        isSaved: () => accountSolved !== null,
        // The account could not be loaded, so nobody knows if someone is logged in
        isUnavailable: () => isUnavailable,
        // For results that the server already saved in the account
        markSolved(id) {
            if (accountSolved) accountSolved.add(id);
        },
        
        // Save a checked answer in this browser. The server sends a record when no account has it.
        saveCheck({ check, solved }) {
            const history = readBrowser();
            history.checks = [...history.checks, check].slice(-MAX_CHECKS);
            addSolved(history, solved, check.at);
            writeBrowser(history);
        },
        
        /**
         * Save a finished exam that no account has yet
         * @returns {Promise<boolean>} true when it is in this browser only
         */
        async saveExam(record) {
            const { user } = await window.ckbAccount.ready;
            // Someone who logged in after the exam decided there what happens to this browser's history
            if (user && record.exam.id in readBrowser().exams) return true;
            if (user) {
                try {
                    await window.ckbAccount.post('import', addExam({ solved: {}, checks: [], exams: {} }, record));
                    return false;
                } catch (error) {
                    // For example when the log-in has expired. The profile page offers it again.
                    console.error('Error saving the exam in the account:', error);
                }
            }
            writeBrowser(addExam(readBrowser(), record));
            return true;
        },
        
        /** What this browser has saved, like "3 solved questions and 1 exam". Empty when there is nothing. */
        describeBrowser() {
            const { solved, checks, exams } = readBrowser();
            const parts = [
                [Object.keys(solved).length, 'solved question'],
                [checks.length, 'answer check'],
                [Object.keys(exams).length, 'finished exam']
            ].filter(([number]) => number > 0).map(([number, word]) => count(number, word));
            return parts.length < 2 ? parts.join('') : `${parts.slice(0, -1).join(', ')} and ${parts[parts.length - 1]}`;
        },
        
        /** Move the history of this browser to the account of the logged-in user */
        async importBrowser() {
            await window.ckbAccount.post('import', readBrowser());
            // It belongs to this account now, not to the next person who logs in here
            clearBrowser();
        },
        clearBrowser,
        
        // The question to continue with: the next unsolved one of the same certification
        // and topic, or else of the same certification, or else any other unsolved one
        next(questions, currentId) {
            const solved = read();
            const index = questions.findIndex(question => question.id === currentId);
            const current = questions[index];
            const rest = [...questions.slice(index + 1), ...questions.slice(0, Math.max(index, 0))]
                .filter(question => !solved.has(question.id));
            const isSame = (question, ...names) => names.every(name => question[name] === current?.[name]);
            return rest.find(question => isSame(question, 'category', 'topic'))
                || rest.find(question => isSame(question, 'category'))
                || rest[0];
        }
    };
})();
