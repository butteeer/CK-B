/**
 * Exam State
 * Keeps flags, check results, solutions and the open question in this browser, so that loading the
 * page again doesn't lose them. Only the state of the last session is kept.
 */

const KEY = 'ckb_exam_state';

/**
 * @param {string} session - Tells the sessions apart, saved state of another one is ignored
 * @returns {Object} { question, flagged: [], results: { [questionId]: result }, solutions: { [questionId]: how it was left }, hasSolutions }
 */
function loadState(session) {
    const empty = { session, question: null, flagged: [], results: {}, solutions: {}, hasSolutions: false };
    try {
        const saved = JSON.parse(localStorage.getItem(KEY));
        return saved?.session === session ? { ...empty, ...saved } : empty;
    } catch (error) {
        return empty;
    }
}

function saveState(state) {
    try {
        localStorage.setItem(KEY, JSON.stringify(state));
    } catch (error) {
        // Storage can be full or turned off. The exam works without it.
        console.error('Error saving the state of the exam:', error);
    }
}

function clearState() {
    try {
        localStorage.removeItem(KEY);
    } catch (error) {
        console.error('Error clearing the state of the exam:', error);
    }
}

export { loadState, saveState, clearState };
