/**
 * Results page: waits for the evaluation, then shows the score and what to improve
 */
(function() {
    const API = '/facilitator/api/v1';
    const POLL_MS = 2000;
    const SLOW_MS = 5 * 60 * 1000;
    
    const $ = id => document.getElementById(id);
    const { el, count, ask } = window.ckbUi;
    const examId = new URLSearchParams(window.location.search).get('id');
    
    let retry = load;
    let examName = 'Exam results';
    
    // --- Loading ---
    
    function show(id) {
        ['pageLoader', 'errorMessage', 'resultsContent'].forEach(other => { $(other).hidden = other !== id; });
    }
    
    function showLoader(title, isEvaluation) {
        $('loaderTitle').textContent = title;
        $('evaluationInfo').hidden = !isEvaluation;
        show('pageLoader');
    }
    
    function showError(title, text, action = 'Try again', onAction = load) {
        document.title = 'Exam results | CK-B';
        $('errorTitle').textContent = title;
        $('errorText').textContent = text;
        $('retryButton').textContent = action;
        $('retryButton').hidden = !action;
        retry = onAction;
        show('errorMessage');
    }
    
    async function get(path, read = response => response.json()) {
        const response = await fetch(`${API}${path}`);
        if (!response.ok) {
            const error = new Error(`Status ${response.status}`);
            error.status = response.status;
            throw error;
        }
        return read(response);
    }
    
    async function load() {
        if (!examId) {
            showError('No exam chosen', 'Open the results from the exam itself, or from the bar at the top of the home page.', null);
            return;
        }
        showLoader('Loading your results...');
        try {
            // Ask for the status first: while an exam is scored again, the old score is still there
            const { status } = await get(`/exams/${examId}/status`);
            if (status === 'EVALUATING') {
                await waitForEvaluation();
            } else if (status === 'EVALUATION_FAILED') {
                showEvaluationFailed();
                return;
            } else if (status !== 'EVALUATED') {
                showError('This exam has no score yet', 'End the exam first, then all your answers are scored.', 'Open the exam', () => { window.location.href = `/exam.html?id=${examId}`; });
                return;
            }
            await loadResult();
        } catch (error) {
            console.error('Error loading the results:', error);
            if (error.status === 404) {
                showError('These results are gone', 'The session of this exam was deleted, and the details went with it. Your score is still in your history.', null);
            } else if (error.message === 'EVALUATION_FAILED') {
                showEvaluationFailed();
            } else {
                showError('The results could not be loaded', 'CK-B could not be reached. Check that it is running, then try again.');
            }
        }
    }
    
    const showEvaluationFailed = () => showError('Your answers could not be scored', 'Something went wrong while they were checked. Your work is still in the environment, so you can try it again.', 'Score it again', evaluate);
    
    // Resolves when the evaluation is done. It goes on in the server, so there is no reason to give up.
    async function waitForEvaluation() {
        const startedAt = Date.now();
        document.title = 'Scoring... | CK-B';
        $('evaluationMeter').hidden = true;
        $('evaluationTime').textContent = '';
        showLoader('Checking your answers...', true);
        while (true) {
            const elapsed = Date.now() - startedAt;
            let note = elapsed > SLOW_MS ? ' This takes longer than usual, but it is still going on.' : '';
            try {
                const { status, progress } = await get(`/exams/${examId}/status`);
                if (status === 'EVALUATED') return;
                if (status !== 'EVALUATING') throw new Error(status);
                if (progress?.total) {
                    $('evaluationMeter').max = progress.total;
                    $('evaluationMeter').value = progress.done;
                    $('evaluationMeter').hidden = false;
                    note = ` ${progress.done} of ${progress.total} questions done.${note}`;
                }
            } catch (error) {
                if (error.status === 404 || error.message === 'EVALUATION_FAILED') throw error;
                note = ' Connection problem, trying again...';
            }
            const seconds = Math.floor(elapsed / 1000);
            $('evaluationTime').textContent = `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')} min.${note}`;
            await new Promise(resolve => setTimeout(resolve, POLL_MS));
        }
    }
    
    async function loadResult() {
        const { data: result } = await get(`/exams/${examId}/result`);
        // The rest is extra. The score must also show when one of these is missing.
        const [session, questions, answers, practice] = (await Promise.allSettled([
            get('/exams/current?optional=true'),
            get(`/exams/${examId}/questions`),
            get(`/exams/${examId}/answers`, response => response.text()),
            get('/practice/questions')
        ])).map(({ value }) => value);
        render(result, {
            exam: session?.id === examId ? session.info : null,
            questions: questions?.questions || [],
            answers: answers === undefined ? null : window.ckbSplitAnswers(answers),
            practice: practice || []
        });
        if (result.record) saveRecord(result.record);
    }
    
    // Save the score in the history, when it was evaluated without an account
    async function saveRecord(record) {
        try {
            const isBrowserOnly = await window.ckbProgress.saveExam(record);
            const { user } = await window.ckbAccount.ready;
            $('keepScoreLink').href = user ? '/profile' : '/signup?next=/profile';
            $('browserOnly').hidden = !isBrowserOnly;
        } catch (error) {
            console.error('Error saving the score:', error);
        }
    }
    
    // --- Results ---
    
    const byNumber = (a, b) => parseInt(a.id, 10) - parseInt(b.id, 10);
    const sum = (steps, name) => steps.reduce((total, step) => total + step[name], 0);
    
    function render(result, { exam, questions, answers, practice }) {
        examName = exam?.name || examName;
        const entries = [...(result.evaluationResults || [])].sort(byNumber).map(({ id, verificationResults }) => {
            const steps = [...verificationResults].sort(byNumber);
            const question = questions.find(candidate => String(candidate.id) === String(id)) || {};
            const practiced = practice.find(candidate => candidate.id === `${exam?.id}-${id}`);
            const score = sum(steps, 'score');
            const possible = sum(steps, 'weightage');
            return {
                id, steps, score, possible,
                state: score === possible ? 'full' : score > 0 ? 'partial' : 'none',
                title: question.title || practiced?.title || '',
                text: question.question || '',
                fetchSolution: async () => {
                    const all = answers || window.ckbSplitAnswers(await get(`/exams/${examId}/answers`, response => response.text()));
                    return all.find(answer => answer.id === String(id))?.body;
                },
                practiceId: practiced?.id
            };
        });
        const countOf = state => entries.filter(entry => entry.state === state).length;
        const lost = entries.length - countOf('full');
        
        document.title = `${result.percentageScore}% | ${examName} | CK-B`;
        $('examName').textContent = examName;
        $('scorePercent').textContent = `${result.percentageScore}%`;
        $('scoreRing').style.setProperty('--score', result.percentageScore);
        $('scoreRing').className = `score-ring rank-${result.rank}`;
        $('totalScore').textContent = result.totalScore;
        $('totalPossibleScore').textContent = result.totalPossibleScore;
        $('questionSummary').textContent = [
            `${countOf('full')} of ${count(entries.length, 'question')} solved`,
            countOf('partial') && `${countOf('partial')} partly solved`,
            countOf('none') && `${countOf('none')} without points`
        ].filter(Boolean).join(', ');
        $('completedAt').textContent = `Finished ${new Date(result.completedAt).toLocaleString('en', { dateStyle: 'medium', timeStyle: 'short' })}`;
        $('viewAnswersBtn').href = `/answers.html?id=${examId}`;
        $('currentExamBtn').href = `/exam.html?id=${examId}`;
        
        $('questionMap').replaceChildren(...entries.map(createTile));
        $('questionsContainer').replaceChildren(...entries.map(createCard));
        $('showLost').textContent = `Lost points (${lost})`;
        $('showAll').textContent = `All (${entries.length})`;
        $('showLost').disabled = lost === 0;
        showQuestions(lost > 0 && lost < entries.length);
        show('resultsContent');
        openHash();
    }
    
    const STATE_TEXT = { full: 'solved', partial: 'partly solved', none: 'no points' };
    
    function createTile(entry) {
        const link = el('a', entry.state);
        link.href = `#question-${entry.id}`;
        link.title = entry.title;
        link.append(
            el('span', 'visually-hidden', 'Question '),
            el('span', '', String(entry.id)),
            el('strong', '', entry.state === 'full' ? '✓' : `${entry.score}/${entry.possible}`),
            el('span', 'visually-hidden', ` ${STATE_TEXT[entry.state]}`)
        );
        return link;
    }
    
    function createCard(entry) {
        const card = el('section', 'question-card');
        card.id = `question-${entry.id}`;
        card.dataset.state = entry.state;
        card.tabIndex = -1;
        
        const title = el('h3', 'question-title', `Question ${entry.id}`);
        title.id = `question-title-${entry.id}`;
        if (entry.title) title.append(' ', el('span', '', entry.title));
        card.setAttribute('aria-labelledby', title.id);
        const header = el('div', 'question-header');
        header.append(title, el('span', `question-score ${entry.state}`, `${entry.score} of ${entry.possible}`));
        
        const steps = el('ul', 'verification-items');
        steps.append(...entry.steps.map(step => {
            const item = el('li', `verification-item ${step.validAnswer ? 'status-success' : 'status-failure'}`);
            const mark = el('span', '', step.validAnswer ? '✓' : '✗');
            mark.setAttribute('aria-hidden', 'true');
            item.append(
                mark,
                el('span', 'visually-hidden', step.validAnswer ? 'Passed:' : 'Failed:'),
                el('span', 'verification-description', step.description),
                el('span', 'verification-score', `${step.score}/${step.weightage}`)
            );
            return item;
        }));
        card.append(header, steps);
        
        const actions = el('div', 'question-actions');
        actions.append(createSolutionToggle(entry, card));
        if (entry.practiceId && entry.state !== 'full') {
            const link = el('a', 'btn btn-secondary btn-sm', 'Practice this question');
            link.href = `/practice?question=${encodeURIComponent(entry.practiceId)}`;
            actions.append(link);
        }
        card.append(actions);
        return card;
    }
    
    // The question and its solution, below the steps
    function createSolutionToggle(entry, card) {
        const button = el('button', 'btn btn-secondary btn-sm', 'Show question and solution');
        button.type = 'button';
        button.setAttribute('aria-expanded', 'false');
        let panel = null;
        button.addEventListener('click', () => {
            if (!panel) {
                panel = el('div', 'question-solution');
                if (entry.text) {
                    const text = el('div', 'solution-question');
                    text.append(window.ckbMarkdown(entry.text));
                    window.ckbUi.addCopyButtons(text);
                    panel.append(el('h4', '', 'Question'), text);
                }
                const solution = el('div');
                panel.append(el('h4', '', 'Solution'), solution);
                // The exam is over, so nothing is left to spoil
                window.ckbSolution.load(solution, entry.fetchSolution, { level: 5, isOpen: true });
                panel.hidden = true;
                card.append(panel);
            }
            panel.hidden = !panel.hidden;
            button.setAttribute('aria-expanded', !panel.hidden);
            button.textContent = panel.hidden ? 'Show question and solution' : 'Hide question and solution';
        });
        return button;
    }
    
    function showQuestions(onlyLost) {
        $('showLost').setAttribute('aria-pressed', onlyLost);
        $('showAll').setAttribute('aria-pressed', !onlyLost);
        document.querySelectorAll('.question-card').forEach(card => {
            card.hidden = onlyLost && card.dataset.state === 'full';
        });
    }
    
    $('showLost').addEventListener('click', () => showQuestions(true));
    $('showAll').addEventListener('click', () => showQuestions(false));
    
    // The overview also links to questions that are not shown right now
    function openHash() {
        const card = /^#question-\w+$/.test(window.location.hash) && document.querySelector(window.location.hash);
        if (!card) return;
        if (card.hidden) showQuestions(false);
        card.scrollIntoView();
        card.focus({ preventScroll: true });
    }
    
    window.addEventListener('hashchange', openHash);
    
    // --- Actions ---
    
    $('retryButton').addEventListener('click', () => retry());
    
    $('shareResultBtn').addEventListener('click', () => {
        const isLocal = ['localhost', '127.0.0.1'].includes(window.location.hostname);
        const name = examName === 'Exam results' ? 'a Kubernetes practice exam' : examName;
        window.ckbShare({
            title: 'My CK-B result',
            text: `I scored ${$('scorePercent').textContent} on ${name}, solved on a real cluster.`,
            // A localhost address is of no use to anyone else
            url: isLocal ? undefined : window.location.origin
        });
    });
    
    async function evaluate() {
        showLoader('Starting...');
        try {
            const response = await fetch(`${API}/exams/${examId}/evaluate`, { method: 'POST' });
            if (!response.ok) throw new Error(`Status ${response.status}`);
        } catch (error) {
            console.error('Error starting the evaluation:', error);
            showError('Your answers could not be scored', 'CK-B could not start it. Your last score is kept.', 'Back to the last score', load);
            return;
        }
        load();
    }
    
    $('reEvaluateBtn').addEventListener('click', evaluate);
    
    $('terminateBtn').addEventListener('click', async event => {
        const button = event.currentTarget;
        const isSure = await ask({
            title: 'Delete this session?',
            text: 'The environment and everything you did in it are deleted, and you can\'t open these details again. Your score stays in your history.',
            action: 'Delete session',
            danger: true
        });
        if (!isSure) return;
        button.disabled = true;
        button.textContent = 'Deleting...';
        try {
            const response = await fetch(`${API}/exams/${examId}/terminate`, { method: 'POST' });
            // It can be gone already, when it was ended in another tab
            if (!response.ok && response.status !== 404) throw new Error(`Status ${response.status}`);
            window.location.href = '/';
        } catch (error) {
            console.error('Error deleting the session:', error);
            button.disabled = false;
            button.textContent = 'Delete session';
            window.ckbUi.tell({ title: 'The session could not be deleted', text: 'Please try again in a moment.' });
        }
    });
    
    load();
})();
