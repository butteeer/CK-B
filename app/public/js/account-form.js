/**
 * Sign-up and log-in page. The address decides which of the two is shown.
 */
(function() {
    const isSignUp = window.location.pathname === '/signup';
    const $ = id => document.getElementById(id);
    const NOTES = {
        username: isSignUp ? '3 to 20 letters, numbers, - or _' : '',
        password: isSignUp ? 'At least 8 characters. Write it down, it can\'t be reset by email.' : ''
    };
    
    const text = isSignUp
        ? {
            title: 'Sign up',
            intro: 'Your account saves what you practice and shows it on your profile. It is stored on this CK-B server only.',
            action: 'Sign up',
            switchText: 'Already have an account?',
            switchTo: '/login',
            switchLink: 'Log in'
        }
        : {
            title: 'Log in',
            intro: 'Continue where you stopped.',
            action: 'Log in',
            switchText: 'New here?',
            switchTo: '/signup',
            switchLink: 'Sign up'
        };
    
    document.title = `${text.title} | CK-B`;
    $('accountTitle').textContent = text.title;
    $('accountIntro').textContent = text.intro;
    $('submitBtn').textContent = text.action;
    $('switchText').textContent = text.switchText;
    $('switchLink').textContent = text.switchLink;
    $('switchLink').href = text.switchTo + window.location.search;
    $('password').autocomplete = isSignUp ? 'new-password' : 'current-password';
    
    // Where to go afterwards. Only pages of this site, links here can come from anywhere.
    function nextPage() {
        const fallback = '/profile';
        try {
            const next = new URL(new URLSearchParams(window.location.search).get('next') || fallback, window.location.origin);
            const isHere = next.origin === window.location.origin && !['/login', '/signup'].includes(next.pathname);
            return isHere ? next.href : fallback;
        } catch (error) {
            return fallback;
        }
    }
    
    window.ckbAccount.ready.then(({ user }) => {
        if (user) window.location.replace(nextPage());
    });
    
    const history = window.ckbProgress.describeBrowser();
    $('importText').textContent = `Add what was done in this browser without an account: ${history}`;
    $('importChoice').hidden = !history;
    
    function showNote(field, error) {
        const note = $(`${field}Note`);
        note.textContent = error || NOTES[field];
        note.classList.toggle('is-error', Boolean(error));
        $(field).setAttribute('aria-invalid', Boolean(error));
    }
    
    function showError(message) {
        $('formError').textContent = message;
        $('formError').hidden = !message;
    }
    
    ['username', 'password'].forEach(field => {
        showNote(field);
        $(field).addEventListener('input', () => showNote(field));
    });
    
    $('showPassword').addEventListener('click', event => {
        const show = $('password').type === 'password';
        $('password').type = show ? 'text' : 'password';
        event.currentTarget.textContent = show ? 'Hide' : 'Show';
        event.currentTarget.setAttribute('aria-pressed', show);
    });
    
    $('accountForm').addEventListener('submit', async event => {
        event.preventDefault();
        const username = $('username').value.trim();
        const password = $('password').value;
        showError('');
        showNote('username', username ? '' : 'Enter your username.');
        showNote('password', password ? '' : 'Enter your password.');
        if (!username || !password) {
            $(username ? 'password' : 'username').focus();
            return;
        }
        
        $('submitBtn').disabled = true;
        try {
            await window.ckbAccount.post(isSignUp ? 'signup' : 'login', { username, password });
            window.location.replace(await addHistory() ? nextPage() : '/profile');
        } catch (error) {
            $('submitBtn').disabled = false;
            if (error.field) {
                showNote(error.field, error.message);
                $(error.field).focus();
            } else {
                showError(error instanceof TypeError ? 'CK-B could not be reached. Please try again.' : error.message);
            }
        }
    });
    
    /** @returns {Promise<boolean>} false when it failed. The profile page then offers it again. */
    async function addHistory() {
        if (!history || !$('importHistory').checked) return true;
        try {
            await window.ckbProgress.importBrowser();
            return true;
        } catch (error) {
            console.error('Error adding the history:', error);
            return false;
        }
    }
    
    $('username').focus();
})();
