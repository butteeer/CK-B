/**
 * Remembers which practice questions are solved, in this browser only
 */
window.ckbProgress = (function() {
    const KEY = 'ckb_solved_questions';
    
    function read() {
        try {
            const ids = JSON.parse(localStorage.getItem(KEY));
            return new Set(Array.isArray(ids) ? ids : []);
        } catch (error) {
            return new Set();
        }
    }
    
    return {
        solved: read,
        markSolved(id) {
            try {
                localStorage.setItem(KEY, JSON.stringify([...read().add(id)]));
            } catch (error) {
                // Storage can be full or turned off. Practice works without it.
                console.error('Error saving progress:', error);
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
