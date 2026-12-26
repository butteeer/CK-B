/**
 * Remembers which questions are solved: in the account when someone is logged in,
 * or else in this browser only. Needs account.js.
 */
window.ckbProgress = (function() {
    const KEY = 'ckb_solved_questions';
    let accountSolved = null;
    
    function readBrowser() {
        try {
            const ids = JSON.parse(localStorage.getItem(KEY));
            return new Set(Array.isArray(ids) ? ids : []);
        } catch (error) {
            return new Set();
        }
    }
    
    const read = () => accountSolved || readBrowser();

    return {
        // Wait for this before using the functions below
        ready: window.ckbAccount.ready.then(({ user, solved }) => {
            if (user) accountSolved = new Set(solved);
        }),
        solved: read,
        solvedInBrowser: readBrowser,
        isSaved: () => accountSolved !== null,
        markSolved(id) {
            if (accountSolved) {
                // The server already saved it with the check
                accountSolved.add(id);
                return;
            }
            try {
                localStorage.setItem(KEY, JSON.stringify([...readBrowser().add(id)]));
            } catch (error) {
                // Storage can be full or turned off. Practice works without it.
                console.error('Error saving progress:', error);
            }
        },
        clearBrowser() {
            try {
                localStorage.removeItem(KEY);
            } catch (error) {
                console.error('Error clearing progress:', error);
            }
        },
        // The question to continue with: the next unsolved one of the same
        // certification, or else any other unsolved one
        next(questions, currentId) {
            const solved = read();
            const index = questions.findIndex(question => question.id === currentId);
            const rest = [...questions.slice(index + 1), ...questions.slice(0, Math.max(index, 0))]
                .filter(question => !solved.has(question.id));
            return rest.find(question => question.category === questions[index]?.category) || rest[0];
        }
    };
})();
