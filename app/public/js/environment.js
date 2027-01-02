/**
 * What practice questions run on: containers, or virtual machines for questions that need real
 * nodes. The choice is saved in this browser. Without virtual machines, those questions are locked.
 */
window.ckbEnvironment = (function() {
    const KEY = 'ckb_environment';
    let choice = 'containers';
    try {
        if (localStorage.getItem(KEY) === 'vm') choice = 'vm';
    } catch (error) {
        // Storage can be turned off. The choice is then only for this page.
    }
    
    return {
        /** @returns {string} "containers" or "vm" */
        get: () => choice,
        
        set(value) {
            choice = value;
            try {
                localStorage.setItem(KEY, value);
            } catch (error) {
                console.error('Error saving the choice:', error);
            }
        }
    };
})();
