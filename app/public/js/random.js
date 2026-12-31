/**
 * Random practice: a round of questions in random order. The Practice page starts it, the exam page
 * goes on with it. A round is saved in this browser as
 * { pool, size, onlyUnsolved, order, index, solved }: "pool" are the IDs that matched the filters,
 * a size of 0 means no limit, and "solved" has the places in the order that were solved.
 */
window.ckbRandom = (function() {
    const KEY = 'ckb_random';
    
    function shuffle(list) {
        const mixed = [...list];
        for (let i = mixed.length - 1; i > 0; i -= 1) {
            const other = Math.floor(Math.random() * (i + 1));
            [mixed[i], mixed[other]] = [mixed[other], mixed[i]];
        }
        return mixed;
    }
    
    // The question that is open now does not come first, unless it is the only one
    function draw({ pool, onlyUnsolved }, openId, solvedIds) {
        const mixed = shuffle(pool.filter(id => !onlyUnsolved || !solvedIds.has(id)));
        if (mixed[0] === openId) mixed.push(mixed.shift());
        return mixed;
    }
    
    /**
     * @param {Object} options - { pool, size, onlyUnsolved }
     * @param {string} [openId] - The question that is open now
     * @param {Set<string>} solvedIds - Everything that was ever solved
     * @returns {Object|null} A new round, or null when no question is left for it
     */
    function create({ pool, size, onlyUnsolved }, openId, solvedIds) {
        const order = draw({ pool, onlyUnsolved }, openId, solvedIds);
        if (order.length === 0) return null;
        return { pool, size, onlyUnsolved, order: size ? order.slice(0, size) : order, index: 0, solved: [] };
    }
    
    /** @returns {Object|null} The round at its next question, or null when it is over */
    function next(round, solvedIds) {
        const index = round.index + 1;
        if (index < round.order.length) return { ...round, index };
        if (round.size) return null;
        // Without a limit, all questions come again in another order
        const more = draw(round, round.order[round.index], solvedIds);
        return more.length > 0 ? { ...round, index, order: [...round.order, ...more] } : null;
    }
    
    function save(round) {
        try {
            if (round) localStorage.setItem(KEY, JSON.stringify(round));
            else localStorage.removeItem(KEY);
        } catch (error) {
            // Storage can be turned off. The question then opens without its round.
            console.error('Error saving the random round:', error);
        }
    }
    
    /** @returns {Object|null} The saved round, when this question is its current one */
    function read(practiceId) {
        try {
            const round = JSON.parse(localStorage.getItem(KEY));
            return round.order[round.index] === practiceId && Array.isArray(round.pool) && Array.isArray(round.solved) ? round : null;
        } catch (error) {
            return null;
        }
    }
    
    const markSolved = round => ({ ...round, solved: [...new Set([...round.solved, round.index])] });
    
    return { create, next, save, read, markSolved };
})();
