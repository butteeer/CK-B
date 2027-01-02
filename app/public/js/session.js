/**
 * The one running session, which is either an exam or a practice question.
 * Used by the home page and the Practice page. Needs ui.js and environment.js.
 */
window.ckbSession = (function() {
    const API = '/facilitator/api/v1';
    const RESULT_STATES = ['EVALUATING', 'EVALUATED', 'EVALUATION_FAILED'];
    const PREPARING_STATES = ['CREATED', 'PREPARING'];
    const DEFAULT_WARM_UP = 120; // Seconds
    const SETUP_KEY = 'ckb_setup';
    
    const { el, count, formatMinutes, ask, tell, choose, notify, setupLabel, showSetup, setupShare } = window.ckbUi;
    const $ = id => document.getElementById(id);
    const siteTitle = document.title;
    
    let onChange = () => {};
    let waitingFor = null; // ID of the session that is being prepared
    let isStarting = false;
    
    document.body.insertAdjacentHTML('beforeend', `
        <dialog class="ckb-dialog setup-dialog" id="setupDialog" aria-labelledby="setupTitle">
            <h2 id="setupTitle" tabindex="-1" autofocus>Setting up your environment</h2>
            <p class="setup-name" id="setupName"></p>
            <progress class="setup-progress" id="setupProgress" max="100" value="0" aria-label="Setup"></progress>
            <p class="setup-time" id="setupTime"></p>
            <ol class="setup-steps" id="setupSteps" aria-label="Steps" hidden></ol>
            <p class="fine-print" id="setupHint" role="status"></p>
            <div class="setup-preview" id="setupPreview" tabindex="0" role="region" aria-label="The question" hidden></div>
            <div class="dialog-actions"><button type="button" class="btn btn-secondary" id="setupHide">Keep browsing</button></div>
        </dialog>`);
    
    const pageOf = id => `/exam.html?id=${id}`;
    const nameOf = session => session.info?.name || 'Unnamed session';
    
    async function request(path, body) {
        const response = await fetch(`${API}${path}`, body === undefined ? {} : {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body)
        });
        // Error pages from the proxy are not JSON
        const data = await response.json().catch(() => null);
        if (!response.ok || data === null) {
            const error = new Error(data?.message || `Status ${response.status}`);
            error.status = response.status;
            throw error;
        }
        return data;
    }
    
    // Returns the running session, or null when there is none
    async function current() {
        const session = await request('/exams/current?optional=true');
        return session.id ? session : null;
    }
    
    async function terminate(session) {
        try {
            await request(`/exams/${session.id}/terminate`, {});
        } catch (error) {
            if (error.status !== 404) throw error; // It is gone already, which is fine
        }
    }
    
    // --- Bar at the top ---
    
    /**
     * Show the running session in the bar at the top, and follow it when it changes
     * @param {Function} [callback] - Gets the session, or null when there is none
     */
    function watch(callback = () => {}) {
        onChange = callback;
        update();
        // It may have been finished or deleted in another tab
        document.addEventListener('visibilitychange', () => {
            if (document.visibilityState === 'visible' && !waitingFor) update();
        });
    }
    
    async function update() {
        let session = null;
        try {
            session = await current();
        } catch (error) {
            console.error('Error checking the current session:', error);
        }
        if (waitingFor) return; // A new one was started in the meantime
        if (session && PREPARING_STATES.includes(session.status)) waitUntilReady(session);
        else showBar(session);
        onChange(session);
    }
    
    function createAction(text, className, action) {
        const node = el(typeof action === 'string' ? 'a' : 'button', `btn btn-sm ${className}`, text);
        if (typeof action === 'string') {
            node.href = action;
        } else {
            node.type = 'button';
            node.addEventListener('click', action);
        }
        return node;
    }
    
    /** "1 h 20 min left" for a running exam with a clock */
    function describeTimeLeft({ info }) {
        const startTime = Number(info?.events?.examStartTime);
        if (!startTime || info.noTimeLimit || info.practice || !info.examDurationInMinutes) return '';
        const minutes = Math.ceil((startTime + info.examDurationInMinutes * 60000 - Date.now()) / 60000);
        if (minutes <= 0) return 'time is up';
        return `${formatMinutes(minutes)} left`;
    }
    
    function showBar(session) {
        $('sessionBar').hidden = !session;
        if (!session) return;
        const { status } = session;
        const isPractice = Boolean(session.info?.practice);
        const open = pageOf(session.id);
        const results = `/results?id=${session.id}`;
        const remove = createAction('Delete', 'btn-on-dark', () => askToDelete(session));
        remove.setAttribute('aria-label', 'Delete this session');
        
        let state = isPractice ? 'Practicing' : 'In progress';
        let actions = [createAction(isPractice ? 'Open question' : 'Open exam', 'btn-primary', open), remove];
        if (status === 'PREPARATION_FAILED') {
            state = 'Setup failed';
            actions = [createAction('Try again', 'btn-primary', () => retry(session)), remove];
        } else if (status === 'EVALUATING') {
            state = 'Being scored';
            actions = [createAction('View results', 'btn-primary', results)];
        } else if (RESULT_STATES.includes(status)) {
            state = status === 'EVALUATED' ? 'Finished' : 'Not scored yet';
            actions = [createAction('View results', 'btn-primary', results), createAction('Open exam', 'btn-on-dark', open), remove];
        }
        fillBar(state, nameOf(session), status === 'READY' ? describeTimeLeft(session) : '', actions);
    }
    
    // The color of the dot, and if there is a progress line. The others are green.
    const BAR_KINDS = { 'Setting up': 'busy', 'Being scored': 'busy', Deleting: 'busy', 'Setup failed': 'failed', 'Not scored yet': 'failed' };
    
    function fillBar(state, name, note, actions) {
        $('sessionBar').dataset.kind = BAR_KINDS[state] || '';
        $('sessionBar').style.setProperty('--share', 0);
        $('sessionState').textContent = state;
        $('sessionName').textContent = name;
        $('sessionNote').textContent = note;
        $('sessionActions').replaceChildren(...actions);
        $('sessionBar').hidden = false;
    }
    
    async function askToDelete(session) {
        const isExam = !session.info?.practice;
        const isScored = session.status === 'EVALUATED';
        const isSure = await ask({
            title: 'Delete this session?',
            text: isScored
                ? 'The environment and the details of your result are deleted. Your score stays in your history.'
                : `The environment and everything you did in it are deleted${isExam && session.status !== 'PREPARATION_FAILED' ? ', and you get no score' : ''}.`,
            action: 'Delete session',
            danger: true
        });
        if (!isSure) return;
        fillBar('Deleting', nameOf(session), '', []);
        try {
            await terminate(session);
        } catch (error) {
            console.error('Error deleting the session:', error);
            tell({ title: 'The session could not be deleted', text: 'Please try again in a moment.' });
        }
        update();
    }
    
    // --- Starting ---
    
    /**
     * Start a session. If one is already open, the user decides what happens to it.
     * @param {Object} options - { name, path, body, preview, onStarted }. The body is sent with a POST to
     *   the path. preview: a Node to read while the environment is set up. onStarted runs when the server
     *   has accepted it.
     */
    async function start(options) {
        if (isStarting) return; // A second click
        isStarting = true;
        try {
            await startNew(options);
        } finally {
            isStarting = false;
        }
    }
    
    async function startNew(options) {
        let session = null;
        try {
            session = await current();
        } catch (error) {
            // Go ahead, the server refuses a second session anyway
            console.error('Error checking the current session:', error);
        }
        if (session && session.id === waitingFor) {
            $('setupDialog').showModal();
            return;
        }
        const { questionId } = options.body;
        if (session?.status === 'READY' && session.info?.practice && questionId) {
            if (session.info.practice.id === questionId) {
                options.onStarted?.();
                window.location.href = pageOf(session.id);
                return;
            }
            // Practice questions can share a cluster
            await create({ ...options, path: `/practice/${session.id}/question`, sharesCluster: true });
            return;
        }
        if (session && !await makeRoom(session)) return;
        await create(options);
    }
    
    /** @returns {Promise<boolean>} true when nothing is in the way of a new session anymore */
    async function makeRoom(session) {
        const name = nameOf(session);
        const { status } = session;
        if (PREPARING_STATES.includes(status)) {
            await tell({ title: 'Another environment is being set up', text: `${name} is being prepared right now, and only one environment can run at a time. Wait until it is ready.` });
            return false;
        }
        if (status === 'EVALUATING') {
            const goes = await ask({ title: 'Your exam is being scored', text: `${name} is being checked right now. This takes 2 to 3 minutes. You can start something new after that.`, action: 'Go to the results', cancel: 'Wait here' });
            if (goes) window.location.href = `/results?id=${session.id}`;
            return false;
        }
        if (status !== 'PREPARATION_FAILED') {
            const isScored = status === 'EVALUATED';
            const isPractice = Boolean(session.info?.practice);
            const choice = await choose({
                title: isScored ? 'Your last environment is still open' : 'You already have a session open',
                text: isScored
                    ? `${name} is finished, but its environment is still there, and only one can run at a time. If you delete it, your score stays in your history. The details of the result are gone.`
                    : `${name} is still open, and only one environment can run at a time. If you delete it, your work in it is gone${isPractice ? '' : ' and you get no score'}.`,
                choices: [
                    isScored
                        ? { value: 'delete', text: 'Delete it and start', className: 'btn-primary' }
                        : { value: 'open', text: 'Go back to it', className: 'btn-primary' },
                    isScored
                        ? { value: 'results', text: 'View results' }
                        : { value: 'delete', text: 'Delete it and start the new one', className: 'btn-outline-danger' },
                    { value: '', text: 'Cancel' }
                ]
            });
            if (choice === 'open') window.location.href = pageOf(session.id);
            if (choice === 'results') window.location.href = `/results?id=${session.id}`;
            if (choice !== 'delete') return false;
        }
        openSetup({ name, hint: 'Deleting the open session first. This can take a minute.' });
        try {
            await terminate(session);
            return true;
        } catch (error) {
            console.error('Error deleting the open session:', error);
            $('setupDialog').close();
            await tell({ title: 'The open session could not be deleted', text: 'Nothing was started. Please try again in a moment.' });
            return false;
        }
    }
    
    async function create(options) {
        const { name, path, body } = options;
        openSetup({ ...options, hint: 'Starting...' });
        try {
            const environment = body.questionId && window.ckbEnvironment.get();
            const { id } = await request(path, { ...body, environment, userAgent: navigator.userAgent });
            options.onStarted?.();
            const session = { id, status: 'PREPARING', info: { name, practice: body.questionId && { id: body.questionId } } };
            waitUntilReady(session, options); // Not awaited, it takes minutes
            onChange(session);
        } catch (error) {
            console.error('Error starting the session:', error);
            $('setupDialog').close();
            await tell({
                title: 'The environment could not be started',
                text: [403, 503].includes(error.status) ? error.message : error.status === 409
                    ? options.sharesCluster ? error.message : 'Another session was started in the meantime, probably in another tab. You find it at the top of this page.'
                    : error.status === 404
                        ? 'It is not on this server anymore. Load the page again to see what there is now.'
                        : 'CK-B could not be reached, or it has a problem. Please try again in a moment.'
            });
            update();
        }
    }
    
    // Start a session again whose environment could not be prepared
    async function retry(session) {
        const { name, id, practice, noTimeLimit } = session.info || {};
        let options = { name, path: '/practice', body: { questionId: practice?.id } };
        if (!practice) {
            try {
                const lab = (await request('/assements/')).find(candidate => candidate.id === id);
                options = { name, path: '/exams/', body: { ...lab, noTimeLimit: Boolean(noTimeLimit) } };
            } catch (error) {
                console.error('Error loading the exam:', error);
                tell({ title: 'CK-B could not be reached', text: 'Please try again in a moment.' });
                return;
            }
        }
        if (await makeRoom(session)) await create(options);
    }
    
    // --- Waiting for the environment ---
    
    function openSetup({ name, hint, preview }) {
        $('setupName').textContent = name;
        $('setupHint').textContent = hint;
        $('setupTime').textContent = '';
        $('setupProgress').value = 0;
        showSetup($('setupSteps'), null);
        $('setupPreview').hidden = !preview;
        if (preview) $('setupPreview').replaceChildren(preview.cloneNode(true));
        $('setupHide').hidden = true;
        if (!$('setupDialog').open) $('setupDialog').showModal();
    }
    
    // There is nothing to come back to before the server has the session
    $('setupDialog').addEventListener('cancel', event => {
        if ($('setupHide').hidden) event.preventDefault();
    });
    $('setupHide').addEventListener('click', () => $('setupDialog').close());
    
    function formatElapsed(seconds) {
        return `${Math.floor(seconds / 60)}:${String(Math.floor(seconds % 60)).padStart(2, '0')}`;
    }
    
    // Another tab, or the next page, should go on with the same clock
    function saveSetup(setup) {
        try {
            localStorage.setItem(SETUP_KEY, JSON.stringify(setup));
        } catch (error) {
            // Storage can be turned off. The time is then only right on this page.
        }
        return setup;
    }
    
    function readSetup(id) {
        try {
            const setup = JSON.parse(localStorage.getItem(SETUP_KEY));
            return setup?.id === id ? setup : null;
        } catch (error) {
            return null;
        }
    }
    
    /** Follow the setup until the environment is ready. It opens by itself while the dialog is open. */
    async function waitUntilReady(session, options) {
        const { id } = session;
        const name = nameOf(session);
        waitingFor = id;
        const { startedAt, sharesCluster } = options
            ? saveSetup({ id, startedAt: Date.now(), sharesCluster: Boolean(options.sharesCluster) })
            : readSetup(id) || { startedAt: Date.parse(session.info?.createdAt) || Date.now() };
        const showProgress = createAction('Show progress', 'btn-primary', () => $('setupDialog').showModal());
        if (!options) $('setupName').textContent = name;
        $('setupHide').hidden = false;
        fillBar('Setting up', name, '', [showProgress]);
        
        const finish = () => {
            waitingFor = null;
            const wasOpen = $('setupDialog').open;
            $('setupDialog').close();
            return wasOpen;
        };
        
        while (true) {
            let data = null;
            try {
                data = await request(`/exams/${id}/status`);
            } catch (error) {
                if (error.status === 404) {
                    finish();
                    notify(`${name} was deleted in another tab.`);
                    update();
                    return;
                }
                console.error('Error checking the session status:', error);
            }
            
            if (data?.status === 'READY') {
                if ($('setupDialog').open) {
                    $('setupProgress').value = 100;
                    $('setupHint').textContent = 'Ready. Opening it now...';
                    window.location.href = pageOf(id);
                    return;
                }
                finish();
                showBar({ ...session, status: 'READY' });
                $('sessionState').textContent = 'Ready';
                document.title = `Ready: ${name}`;
                window.addEventListener('focus', () => { document.title = siteTitle; }, { once: true });
                notify(`${name} is ready.`);
                onChange({ ...session, status: 'READY' });
                return;
            }
            if (data?.status === 'PREPARATION_FAILED') {
                finish();
                const failed = { ...session, status: 'PREPARATION_FAILED' };
                showBar(failed);
                onChange(failed);
                const again = await ask({
                    title: 'The environment could not be set up',
                    text: data.setup?.problem
                        || `Something went wrong while ${name} was prepared${data.setup ? `, at the step "${setupLabel(data.setup)}"` : ''}. This can happen when the computer that runs CK-B is busy or offline.`,
                    action: 'Try again',
                    cancel: 'Not now'
                });
                if (again) retry(options ? await current() || failed : failed);
                else update();
                return;
            }
            
            const elapsed = Math.max(0, (Date.now() - startedAt) / 1000);
            showElapsed(elapsed, data, sharesCluster);
            // The last steps stay while the server can't be reached
            if (data?.setup) {
                showSetup($('setupSteps'), data.setup);
                $('setupProgress').value = setupShare(data.setup) * 100;
                $('sessionBar').style.setProperty('--share', setupShare(data.setup));
                $('sessionNote').textContent = `${setupLabel(data.setup)}, ${formatElapsed(elapsed)}`;
            }
            await new Promise(resolve => setTimeout(resolve, 1000));
        }
    }
    
    /** What happens right now, in a sentence */
    function describeSetup(setup, sharesCluster) {
        const has = name => setup?.steps.some(step => step.name === name);
        if (has('prepare')) return 'Ubuntu and Kubernetes are downloaded, and three virtual machines are made from them. This only happens the first time.';
        if (has('machines')) return 'Three virtual machines are being started for you.';
        return sharesCluster && !has('cluster') ? 'Your cluster is prepared for this question.' : 'A cluster is being started for you.';
    }
    
    function showElapsed(elapsed, data, sharesCluster) {
        const expected = data?.warmUpTimeInSeconds || DEFAULT_WARM_UP;
        const usual = expected < 60 ? 'less than a minute' : `about ${count(Math.ceil(expected / 60), 'minute')}`;
        const isLate = elapsed > expected * 1.3;
        $('setupTime').textContent = `${formatElapsed(elapsed)}, usually ${usual}`;
        $('sessionNote').textContent = formatElapsed(elapsed);
        const hint = !data
            ? 'CK-B can\'t be reached. Trying again...'
            : isLate
                ? 'This takes longer than usual, but it is still running. The first start on a computer also downloads Kubernetes.'
                : `${describeSetup(data.setup, sharesCluster)} It opens by itself when it is ready. You can also keep browsing, and open it from the top of the page later.`;
        // Only when it changes, because screen readers read it every time
        if ($('setupHint').textContent !== hint) $('setupHint').textContent = hint;
    }
    
    return { watch, start };
})();
