/**
 * The logged-in user, and the account links in the page header
 */
window.ckbAccount = (function() {
    const API = '/facilitator/api/v1/account';
    
    async function load() {
        try {
            const response = await fetch(API);
            if (!response.ok) throw new Error(`Status ${response.status}`);
            return await response.json();
        } catch (error) {
            // Everything except the history works without an account
            console.error('Error loading the account:', error);
            return { user: null };
        }
    }
    
    async function post(action, body) {
        const response = await fetch(`${API}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body || {})
        });
        const data = await response.json().catch(() => ({}));
        if (!response.ok) {
            const error = new Error(data.message || 'Something went wrong. Please try again.');
            error.field = data.field;
            throw error;
        }
        return data;
    }
    
    function link(href, className, text) {
        const node = document.createElement('a');
        node.href = href;
        node.className = className;
        node.textContent = text;
        return node;
    }
    
    function showLinks({ user }) {
        const slot = document.getElementById('siteAccount');
        if (!slot) return;
        if (user) {
            const profile = link('/profile', 'account-link', user.username);
            profile.title = 'Your profile';
            if (window.location.pathname === '/profile') profile.setAttribute('aria-current', 'page');
            slot.replaceChildren(profile);
            return;
        }
        // Come back to this page afterwards, unless it is a log-in page itself
        const isAccountPage = ['/login', '/signup'].includes(window.location.pathname);
        const query = isAccountPage ? window.location.search : `?next=${encodeURIComponent(window.location.pathname + window.location.search)}`;
        slot.replaceChildren(
            link(`/login${query}`, 'account-link', 'Log in'),
            link(`/signup${query}`, 'btn btn-primary btn-sm', 'Sign up')
        );
    }
    
    const ready = load();
    ready.then(showLinks);
    
    return { ready, post };
})();
