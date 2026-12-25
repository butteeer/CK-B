/**
 * The one running session, which is either an exam or a practice question.
 * Used by the home page and the Practice page. Needs Bootstrap.
 */
window.ckbSession = (function() {
    const API = '/facilitator/api/v1';
    const RESULT_STATES = ['EVALUATING', 'EVALUATED'];
    
    document.body.insertAdjacentHTML('beforeend', `
        <div class="modal fade" id="activeExamModal" tabindex="-1" aria-labelledby="activeExamTitle" aria-hidden="true">
            <div class="modal-dialog modal-dialog-centered">
                <div class="modal-content">
                    <div class="modal-body">
                        <h2 id="activeExamTitle">You already have a session open</h2>
                        <p><strong id="activeExamName"></strong> is still open, and only one session can run at a time. Ending it deletes its environment and progress.</p>
                        <div class="modal-actions">
                            <button type="button" class="btn btn-primary" id="continueSessionBtn">Go to open session</button>
                            <button type="button" class="btn btn-outline-danger" id="terminateAndProceedBtn">End it and start the new one</button>
                        </div>
                    </div>
                </div>
            </div>
        </div>
        <div class="loading-overlay" id="loadingOverlay" role="status">
            <div class="loading-content">
                <h2>Setting up your environment</h2>
                <p class="loading-exam" id="examInfo"></p>
                <div class="custom-progress-bar"><div class="custom-progress" id="progressBar"></div></div>
                <p id="loadingMessage"></p>
                <p class="fine-print" id="loadingHint"></p>
            </div>
        </div>`);
    
    const $ = id => document.getElementById(id);
    const activeExamModal = new bootstrap.Modal($('activeExamModal'));
    let openSession = null;
    let pendingStart = null;
    
    const pageOf = id => `/exam.html?id=${id}`;
    
    // Returns the running session, or null when there is none
    async function current() {
        const response = await fetch(`${API}/exams/current`);
        if (response.status === 404) return null;
        if (!response.ok) throw new Error(`Status ${response.status}`);
        const session = await response.json();
        return session.id ? session : null;
    }
    
    async function post(path, body) {
        const response = await fetch(`${API}${path}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body || {})
        });
        if (!response.ok) throw new Error(`Status ${response.status}`);
        return response.json();
    }
    
    // Show the running session in the bar at the top, or its setup progress
    async function showBar() {
        let session = null;
        try {
            session = await current();
        } catch (error) {
            console.error('Error checking the current session:', error);
        }
        if (!session) return null;
        
        const name = session.info?.name || 'Unnamed session';
        if (session.status === 'PREPARING' || session.status === 'CREATED') {
            waitUntilReady(session.id, name);
            return session;
        }
        
        const hasResults = RESULT_STATES.includes(session.status);
        const failed = session.status === 'PREPARATION_FAILED';
        $('sessionState').textContent = failed ? 'Setup failed, start it again:' : hasResults ? 'Finished:' : session.info?.practice ? 'Practicing:' : 'In progress:';
        $('sessionOpen').hidden = failed;
        $('sessionOpen').textContent = session.info?.practice ? 'Open question' : 'Open exam';
        $('sessionName').textContent = name;
        $('sessionOpen').href = pageOf(session.id);
        $('sessionResults').href = `/results?id=${session.id}`;
        $('sessionResults').hidden = !hasResults;
        $('sessionBar').hidden = false;
        return session;
    }
    
    // start({ name, path, body }) creates a session with a POST to the path. If one
    // is already open, the user decides what happens to it.
    async function start(request) {
        try {
            openSession = await current();
        } catch (error) {
            // Go ahead, the server refuses a second session anyway
            console.error('Error checking the current session:', error);
            openSession = null;
        }
        
        if (openSession && openSession.status === 'READY' && openSession.info?.practice && request.body.questionId) {
            // Practice questions can share a cluster
            return create({ ...request, path: `/practice/${openSession.id}/question` }, true);
        }
        if (openSession) {
            pendingStart = request;
            $('activeExamName').textContent = openSession.info?.name || 'Another session';
            $('continueSessionBtn').hidden = openSession.status === 'PREPARATION_FAILED';
            activeExamModal.show();
            return;
        }
        return create(request);
    }
    
    $('continueSessionBtn').addEventListener('click', () => {
        window.location.href = pageOf(openSession.id);
    });
    
    $('terminateAndProceedBtn').addEventListener('click', async () => {
        activeExamModal.hide();
        showOverlay(openSession.info?.name || '', 'Ending the open session...');
        try {
            await post(`/exams/${openSession.id}/terminate`);
        } catch (error) {
            console.error('Error ending the open session:', error);
            hideOverlay();
            alert('The open session could not be ended. Please try again.');
            return;
        }
        $('sessionBar').hidden = true;
        create(pendingStart);
    });
    
    async function create({ name, path, body }, reusesCluster) {
        showOverlay(name, 'Starting the environment...', reusesCluster);
        try {
            const session = await post(path, { ...body, userAgent: navigator.userAgent });
            waitUntilReady(session.id, name, reusesCluster);
        } catch (error) {
            console.error('Error starting the session:', error);
            hideOverlay();
            alert('The session could not be started. Please try again.');
        }
    }
    
    // Poll until the environment is ready, then open it
    async function waitUntilReady(id, name, reusesCluster) {
        const startTime = Date.now();
        showOverlay(name, 'Preparing the environment...', reusesCluster);
        
        while (true) {
            try {
                const response = await fetch(`${API}/exams/${id}/status`);
                if (response.status === 404) {
                    // The session was ended from another tab
                    hideOverlay();
                    return;
                }
                if (!response.ok) throw new Error(`Status ${response.status}`);
                const data = await response.json();
                
                if (data.status === 'READY') {
                    $('progressBar').style.width = '100%';
                    $('loadingMessage').textContent = 'Ready. Opening it now...';
                    window.location.href = pageOf(id);
                    return;
                }
                if (data.status === 'PREPARATION_FAILED') {
                    hideOverlay();
                    alert('The environment could not be prepared. Please start again.');
                    return;
                }
                
                const elapsed = (Date.now() - startTime) / 1000;
                const expected = reusesCluster ? 40 : data.warmUpTimeInSeconds || 30;
                $('progressBar').style.width = `${Math.min((elapsed / expected) * 100, 95)}%`;
                $('loadingMessage').textContent = 'Preparing the environment...';
            } catch (error) {
                console.error('Error checking the session status:', error);
                $('loadingMessage').textContent = 'Connection problem. Trying again...';
            }
            await new Promise(resolve => setTimeout(resolve, 1000));
        }
    }
    
    function showOverlay(name, message, reusesCluster) {
        $('examInfo').textContent = name;
        $('loadingMessage').textContent = message;
        $('loadingHint').textContent = reusesCluster
            ? 'Your cluster is already running, so this usually takes less than a minute.'
            : 'This can take 3 to 5 minutes. It opens by itself when it is ready.';
        $('progressBar').style.width = '0';
        $('loadingOverlay').style.display = 'flex';
    }
    
    function hideOverlay() {
        $('loadingOverlay').style.display = 'none';
    }
    
    return { showBar, start };
})();
