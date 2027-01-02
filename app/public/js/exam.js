/**
 * Exam page: a full exam, a single practice question, or a finished exam to look at again
 */

import * as ExamApi from './components/exam-api.js';
import * as Terminal from './components/terminal-service.js';
import { connectToRemoteDesktop, leaveWithoutAsking } from './components/remote-desktop-service.js';
import * as QuestionService from './components/question-service.js';
import * as TimerService from './components/timer-service.js';
import * as UiUtils from './components/ui-utils.js';
import * as WakeLockService from './components/wake-lock-service.js';
import { copyToRemoteDesktop, setupCodeCopy } from './components/clipboard-service.js';
import * as ExamState from './components/exam-state.js';

const VIEW_KEY = 'ckb_exam_view';
const NOTE_KEY = 'ckb_terminal_note';
const NOTICE_MINUTES = [30, 10, 5, 1];
const PREPARING_TEXT = 'Preparing the environment. This usually takes less than a minute.';

const $ = id => document.getElementById(id);
const { el, count, ask, choose, tell, showSetup } = window.ckbUi;
const narrow = window.matchMedia('(max-width: 760px)');

const examId = ExamApi.getExamId();
let info = {}; // What the server knows about the session
let questions = [];
let currentId = null;
let state = null; // What is saved in this browser, see exam-state.js
let practice = null; // Set when practicing a single question: { id, questionId }
let nextPractice = null; // The question to go on with after this one
let round = null; // Random practice, see random.js
let nextRound = null; // The round at its next question, or null after the last one
let practiceTitles = new Map(); // By ID
let answers = null; // The solutions of all questions, once one of them was opened
let isReview = false;

const current = () => questions.find(question => question.id === currentId);

// --- Loading ---

function showLoader(text, setup = null) {
    showSetup($('pageLoaderSteps'), setup);
    $('pageLoaderText').textContent = text;
    $('pageLoader').hidden = false;
    $('mainContainer').inert = true;
}

function hideLoader() {
    $('pageLoader').hidden = true;
    $('mainContainer').inert = false;
}

function readSetting(key) {
    try {
        return localStorage.getItem(key);
    } catch (error) {
        return null;
    }
}

function saveSetting(key, value) {
    try {
        localStorage.setItem(key, value);
    } catch (error) {
        // Storage can be turned off. The page then starts with its defaults.
    }
}

function goTo(address) {
    leaveWithoutAsking();
    window.location.href = address;
}

async function leave(title, text, address = '/') {
    hideLoader();
    await tell({ title, text, action: address === '/' ? 'Go to the home page' : 'See all questions' });
    goTo(address);
}

function leaveClosed() {
    TimerService.stopTimer();
    leave('This is not open anymore', 'The session was deleted, or another question was opened in it, probably in another tab.', practice ? lastList() : '/');
}

async function load() {
    if (!examId) {
        await leave('No exam chosen', 'Choose an exam or a question first. This page then opens by itself.');
        return;
    }
    showLoader('Loading...');
    try {
        const status = await waitUntilPrepared();
        if (status === 'PREPARATION_FAILED') {
            goTo('/'); // It shows which session failed
            return;
        }
        const [session, data] = await Promise.all([ExamApi.fetchCurrentExamInfo(), ExamApi.fetchExamData(examId)]);
        info = session.info || {};
        questions = QuestionService.transformQuestions(data);
        if (questions.length === 0) throw new Error('The exam has no questions');
        practice = info.practice || null;
        isReview = ['EVALUATING', 'EVALUATED'].includes(status);
        if (isReview) await openFinished(status);
        else if (practice) await openPractice();
        else await openExam();
    } catch (error) {
        console.error('Error loading the exam:', error);
        if (error.status === 404) {
            await leave('This session was ended', 'It was deleted here or in another tab. Start again to get a new environment.');
            return;
        }
        hideLoader();
        await tell({
            title: 'The exam could not be loaded',
            text: 'CK-B could not be reached. Your work in the environment is safe. Check that CK-B is running, then try again.',
            action: 'Try again'
        });
        load();
    }
}

// Wait when the page was opened too early. The cluster is still being cleaned then,
// and that would also remove what the user does.
async function waitUntilPrepared() {
    while (true) {
        const { status, setup } = await ExamApi.checkExamStatus(examId);
        if (!['CREATED', 'PREPARING'].includes(status)) return status;
        showLoader(PREPARING_TEXT, setup);
        await new Promise(resolve => setTimeout(resolve, 1000));
    }
}

// Set up everything that is the same for the three kinds of sessions
function setUpPage() {
    // A practice session can get another question, which starts from nothing
    state = ExamState.loadState(practice ? `${examId}/${practice.id}` : examId);
    // A finished exam shows every solution in full, not as it was left during the exam
    if (isReview) state.solutions = {};
    questions.forEach(question => {
        question.flagged = state.flagged.includes(question.id);
        if (!isReview) question.checkResult = state.results[question.id] || null;
    });
    currentId = questions.some(question => question.id === state.question) ? state.question : questions[0].id;
    
    document.title = `${info.name || 'Exam'} | CK-B`;
    $('examName').textContent = practice ? 'Practice' : info.name || '';
    $('questionNav').hidden = questions.length < 2;
    $('questionButtons').hidden = false;
    $('flagQuestionBtn').hidden = Boolean(practice) || isReview;
    $('checkQuestionBtn').hidden = isReview;
    showQuestion(currentId);
}

// The page saves its state when it is left, so it must not have any then
function forgetState() {
    ExamState.clearState();
    state = null;
}

function saveState() {
    if (isReview || !state) return;
    state.question = currentId;
    state.flagged = questions.filter(question => question.flagged).map(question => question.id);
    state.results = Object.fromEntries(questions
        .filter(question => question.checkResult)
        .map(({ id, checkResult: { score, possibleScore, verificationResults } }) => [id, { score, possibleScore, verificationResults }]));
    ExamState.saveState(state);
}

// --- Full exam ---

async function openExam() {
    setUpPage();
    hideLoader();
    const remainingMs = TimerService.getRemainingMs(info);
    if (remainingMs !== null) $('examTimerText').textContent = TimerService.formatTime(remainingMs);
    $('examTimer').hidden = remainingMs === null;
    
    if (info.events?.examStartTime && remainingMs === 0) {
        const wantsScore = await ask({
            title: 'Your time is up',
            text: 'The time of this exam ran out while the page was closed. Get your score now, or go on without a clock and end the exam yourself.',
            action: 'Get my score',
            cancel: 'Go on without a clock'
        });
        $('examTimer').hidden = true;
        if (wantsScore) finishExam();
        else enter();
        return;
    }
    
    const isNew = !info.events?.examStartTime;
    const isStarting = await ask(isNew ? describeStart(remainingMs) : describeReturn(remainingMs));
    if (!isStarting) {
        goTo('/');
        return;
    }
    if (isNew) {
        const examStartTime = Date.now();
        info.events = { ...info.events, examStartTime };
        ExamApi.trackExamEvent(examId, {
            examStartTime,
            userAgent: navigator.userAgent,
            screenResolution: `${window.screen.width}x${window.screen.height}`
        });
    }
    enter();
    startClock();
}

function describeStart(remainingMs) {
    const text = el('div');
    const time = remainingMs === null ? 'no time limit' : TimerService.describeTime(remainingMs);
    text.append(el('p', 'start-facts', `${count(questions.length, 'question')}, ${time}`));
    
    const list = el('ul');
    const addItem = (...parts) => {
        const item = el('li');
        item.append(...parts);
        list.append(item);
    };
    addItem(remainingMs === null
        ? 'The exam ends when you choose End exam.'
        : 'The clock starts when you press Start exam. It keeps running when you close the page.');
    addItem('Work in the desktop or in the terminal, and begin each question with its ', el('code', '', 'ssh'), ' command.');
    addItem('Click on ', el('code', '', 'blue text'), ' in a question to copy it.');
    addItem('Check answer scores one question, as often as you like. You can still change your work afterwards.');
    text.append(list);
    if (window.ckbUi.isPhone()) {
        text.append(el('p', 'start-warning', 'On a phone you can read the questions, but solving them needs a computer with a keyboard.'));
    }
    return { title: `Ready to start ${info.name || 'the exam'}?`, text, action: 'Start exam', cancel: 'Not now' };
}

function describeReturn(remainingMs) {
    const time = info.events.examEndTime
        ? 'You ended this exam, but it has no score yet. Choose End exam to try that again.'
        : remainingMs === null
            ? 'This exam has no time limit.'
            : `You have ${TimerService.describeTime(remainingMs)} left, and the clock is running.`;
    return {
        title: `Continue ${info.name || 'your exam'}?`,
        text: `${time}\nYour work, flags and checked answers are still here.`,
        action: 'Continue exam',
        cancel: 'Not now'
    };
}

function enter() {
    $('endExamBtn').hidden = false;
    // On a phone, full screen only takes away the way back
    if (!narrow.matches) UiUtils.requestFullscreen(document.documentElement);
    WakeLockService.acquireWakeLock();
    openEnvironment();
    $('questionContent').focus({ focusVisible: false });
}

function startClock() {
    const remainingMs = TimerService.getRemainingMs(info);
    if (remainingMs === null) {
        $('examTimer').hidden = true;
        return;
    }
    TimerService.startTimer($('examTimer'), $('examTimerText'), remainingMs, {
        notices: NOTICE_MINUTES,
        onNotice: minutes => UiUtils.showToast(`${count(minutes, 'minute')} left.`, { isUrgent: minutes <= 10, delay: 10000 }),
        onEnd: () => finishExam(true)
    });
}

/** Score the exam and go to the results */
async function finishExam(isTimeUp) {
    TimerService.stopTimer();
    WakeLockService.releaseWakeLock();
    document.querySelectorAll('dialog[open]').forEach(dialog => dialog.close());
    showLoader(isTimeUp ? 'Your time is up. Your answers are being scored...' : 'Ending the exam...');
    if (!info.events?.examEndTime) {
        const examEndTime = Date.now();
        info.events = { ...info.events, examEndTime };
        await ExamApi.trackExamEvent(examId, { examEndTime });
    }
    while (true) {
        try {
            await ExamApi.evaluateExam(examId);
            // Time to read why the page changes
            if (isTimeUp) await new Promise(resolve => setTimeout(resolve, 2500));
            goTo(`/results?id=${examId}`);
            return;
        } catch (error) {
            console.error('Error ending the exam:', error);
            hideLoader();
            const again = await ask({
                title: 'The exam could not be scored',
                text: 'CK-B could not start the scoring. Your work is still in the environment.',
                action: 'Try again',
                cancel: 'Back to the exam'
            });
            if (!again) {
                $('examTimer').hidden = true;
                return;
            }
            showLoader('Ending the exam...');
        }
    }
}

async function confirmEnd() {
    const checked = questions.filter(question => question.checkResult);
    const solved = questions.filter(QuestionService.isSolved);
    const flagged = questions.filter(question => question.flagged);
    const isSure = await ask({
        title: 'End the exam and get your score?',
        text: [
            checked.length ? `You checked ${checked.length} of ${count(questions.length, 'question')}, and ${solved.length} of them ${solved.length === 1 ? 'is' : 'are'} solved.` : 'You did not check any answer yet.',
            flagged.length && `Still flagged: question ${flagged.map(question => question.id).join(', ')}.`,
            'All questions are scored now, also the ones you did not check. This takes 2 to 3 minutes. You can\'t go on with the exam afterwards, but you can still look at your work.'
        ].filter(Boolean).join('\n'),
        action: 'End exam',
        cancel: 'Back to the exam'
    });
    if (isSure) finishExam();
}

$('endExamBtn').addEventListener('click', confirmEnd);

// --- Practice by question ---

// A question that runs on virtual machines stays open when the choice changes in another tab
const environment = () => (practice.machines ? 'vm' : window.ckbEnvironment.get());

async function openPractice() {
    round = window.ckbRandom.read(practice.id);
    setUpPage();
    renderRound();
    $('allQuestionsLink').hidden = false;
    $('allQuestionsLink').href = lastList();
    $('resetQuestionBtn').hidden = false;
    WakeLockService.acquireWakeLock();
    openEnvironment();
    hideLoader();
    $('questionContent').focus({ focusVisible: false });
    
    try {
        const [all] = await Promise.all([ExamApi.fetchPracticeQuestions(environment()), window.ckbProgress.ready]);
        practiceTitles = new Map(all.map(({ id, title }) => [id, title]));
        nextPractice = window.ckbProgress.next(all, practice.id) || null;
        if (round) findNextRound();
        renderResult();
    } catch (error) {
        console.error('Error finding the next question:', error);
        if (round) findNextRound(); // It only misses the title
    }
}

// Without a limit, what was solved decides which questions can come again
function findNextRound() {
    nextRound = window.ckbRandom.next(round, window.ckbProgress.solved());
    const id = nextRound?.order[nextRound.index];
    nextPractice = nextRound ? { id, title: practiceTitles.get(id) || 'another question' } : null;
    renderRound();
}

function renderRound() {
    $('round').hidden = !round;
    if (!round) return;
    const { size, order, index, solved } = round;
    $('roundText').textContent = size === 1 ? 'Random question' : size ? `Random ${index + 1} of ${order.length}` : `Random ${index + 1}, ${solved.length} solved`;
    $('roundSteps').replaceChildren(...(size > 1 ? order : []).map((id, place) => el('i', solved.includes(place) ? 'is-solved' : place === index ? 'is-current' : '')));
    const isLast = Boolean(size) && index === order.length - 1;
    $('roundFinish').hidden = isLast; // The big button says it then
    $('nextQuestionBtn').textContent = isLast ? 'Finish' : 'Next question';
}

async function finishRound() {
    const { solved, index, size, order } = round;
    const isSingle = size === 1;
    const isSolved = QuestionService.isSolved(current());
    const again = window.ckbRandom.create(round, practice.id, window.ckbProgress.solved());
    
    let title = 'Finish this round?';
    if (isSingle) title = isSolved ? 'Solved, well done' : 'What next?';
    else if (size && solved.length === order.length) title = 'All solved, well done';
    else if (size && index === order.length - 1) title = 'That was the last question';
    
    const lines = [];
    if (!isSingle) lines.push(`You solved ${solved.length} of ${count(index + 1, 'random question')}.`);
    if (!isSolved) lines.push("This one isn't solved yet.");
    if (again) lines.push(`${isSingle ? 'Another one' : 'Another round'} comes from the same questions. The cluster is cleaned for it.`);
    
    const choices = [{ value: 'list', text: 'All questions', className: again ? 'btn-secondary' : 'btn-primary' }, { value: '', text: 'Stay here' }];
    if (again) choices.unshift({ value: 'again', text: isSingle ? 'Another random question' : 'Another round', className: 'btn-primary' });
    
    const choice = await choose({ title, text: lines.join('\n'), choices });
    if (choice === 'again') openPracticeQuestion(again.order[0], again);
    if (choice === 'list') {
        window.ckbRandom.save(null);
        goTo(lastList());
    }
}

$('roundFinish').addEventListener('click', finishRound);

// The Practice page saves its address with the filters
function lastList() {
    try {
        const { address } = JSON.parse(sessionStorage.getItem('ckb_practice_list'));
        return address.startsWith('/practice') ? address : '/practice';
    } catch (error) {
        return '/practice';
    }
}

// Prepare a question on the running cluster, then load the page again with it
async function openPracticeQuestion(practiceId, itsRound = round) {
    showLoader(PREPARING_TEXT);
    try {
        await ExamApi.changePracticeQuestion(examId, practice.id, { practiceId, environment: environment() }, setup => showLoader(PREPARING_TEXT, setup));
        forgetState();
        if (itsRound) window.ckbRandom.save(itsRound);
        leaveWithoutAsking();
        window.location.reload();
    } catch (error) {
        console.error('Error changing the practice question:', error);
        if (error.status === 404) {
            leaveClosed();
            return;
        }
        if (error.isFinal) {
            await leave('The question could not be prepared', error.message, '/practice');
            return;
        }
        hideLoader();
        tell({ title: 'The question could not be prepared', text: error.message });
    }
}

async function openNextPractice() {
    if (round && !nextPractice) {
        finishRound();
        return;
    }
    if (!nextPractice) {
        const goesBack = await ask({
            title: 'No next question',
            text: 'You solved every question, or the list could not be loaded.',
            action: 'See all questions',
            cancel: 'Stay here'
        });
        if (goesBack) goTo('/practice');
        return;
    }
    const isSure = QuestionService.isSolved(current()) || await ask({
        title: 'Leave this question?',
        text: `It isn't solved yet. The next one is "${nextPractice.title}". The cluster is cleaned for it, so what you did here is lost.`,
        action: 'Open the next question',
        cancel: 'Stay here'
    });
    if (isSure) openPracticeQuestion(nextPractice.id, nextRound);
}

$('resetQuestionBtn').addEventListener('click', async () => {
    const isSure = await ask({
        title: 'Start this question over?',
        text: 'The cluster is cleaned and the question is prepared again. Everything you did for it is lost.',
        action: 'Start over',
        danger: true
    });
    if (isSure) openPracticeQuestion(practice.id);
});

// --- Finished exam ---

async function openFinished(status) {
    const isScored = status === 'EVALUATED';
    // The questions are also of use without the score
    const result = isScored ? await ExamApi.fetchExamResult(examId).catch(() => null) : null;
    const sum = (steps, name) => steps.reduce((total, step) => total + step[name], 0);
    questions.forEach(question => {
        const steps = result?.evaluationResults?.find(entry => String(entry.id) === question.id)?.verificationResults;
        question.isFinal = true;
        question.checkResult = steps ? { score: sum(steps, 'score'), possibleScore: sum(steps, 'weightage'), verificationResults: steps } : null;
    });
    setUpPage();
    $('modeBadge').hidden = false;
    $('seeResultsLink').href = `/results?id=${examId}`;
    $('seeResultsLink').hidden = false;
    hideLoader();
    
    // Someone who comes from the results already chose to look around
    const comesFromResults = document.referrer.startsWith(`${window.location.origin}/results`);
    const wantsResults = !comesFromResults && await ask({
        title: 'This exam is finished',
        text: isScored
            ? 'Your score is ready. You can also look at the questions and at your work in the environment.'
            : 'Your answers are being checked. You can wait for the score, or look at your work in the environment.',
        action: isScored ? 'See results' : 'Wait for the score',
        cancel: 'Look at my work'
    });
    if (wantsResults) {
        goTo(`/results?id=${examId}`);
        return;
    }
    openEnvironment();
    $('questionContent').focus({ focusVisible: false });
}

// --- Question ---

function showQuestion(id) {
    rememberPlace();
    currentId = id;
    const question = current();
    const index = questions.indexOf(question);
    QuestionService.renderQuestion($('questionContent'), question, practice ? info.name : question.title);
    window.ckbUi.addCopyButtons($('questionContent'), copyToRemoteDesktop);
    
    $('questionDropdown').textContent = `Question ${question.id} of ${questions.length}`;
    $('prevBtn').disabled = index === 0;
    $('nextBtn').disabled = index === questions.length - 1;
    const isLast = !practice && index === questions.length - 1;
    $('nextQuestionBtn').hidden = isLast && isReview;
    $('nextQuestionBtn').textContent = isLast ? 'End exam' : practice ? 'Next question' : 'Next';
    renderFlag();
    renderResult();
    renderList();
    renderSolutionEntry();
    if (state.solutions[id]?.isShown) showPart(true);
    saveState();
}

function move(offset) {
    const next = questions[questions.findIndex(question => question.id === currentId) + offset];
    if (next) showQuestion(next.id);
}

function renderList() {
    QuestionService.renderQuestionList(questions, $('questionDropdownMenu'), currentId, showQuestion);
}

function renderFlag() {
    const { flagged } = current();
    $('flagQuestionBtn').setAttribute('aria-pressed', flagged);
    $('flagQuestionText').textContent = flagged ? 'Flagged' : 'Flag';
}

// The result of the last check. A solved practice question also says what comes next.
function renderResult() {
    const question = current();
    let next = null;
    if (round && !nextPractice && practiceTitles.size && QuestionService.isSolved(question)) {
        next = el('div', 'check-next');
        const button = el('button', 'btn btn-primary btn-sm', 'See how it went');
        button.type = 'button';
        button.addEventListener('click', finishRound);
        next.append(el('p', '', 'That was the last one of this round.'), button);
    } else if (practice && nextPractice && QuestionService.isSolved(question)) {
        next = el('div', 'check-next');
        const button = el('button', 'btn btn-primary btn-sm', 'Open the next question');
        button.type = 'button';
        button.addEventListener('click', openNextPractice);
        next.append(el('p', '', `Next: ${nextPractice.title}`), button);
    }
    QuestionService.renderCheckState(question, next);
}

// Scroll only the question. scrollIntoView would also move the panels around it.
function reveal(node, isAtTop) {
    const content = $('questionContent');
    const box = node.getBoundingClientRect();
    const view = content.getBoundingClientRect();
    const margin = 14;
    if (isAtTop || box.top < view.top || box.height > view.height - 2 * margin) {
        content.scrollTop += box.top - view.top - margin;
    } else if (box.bottom > view.bottom - margin) {
        content.scrollTop += box.bottom - view.bottom + margin;
    }
}

async function checkQuestion() {
    const question = current();
    if (question.checking) return;
    
    // The user may move to another question while the check is running
    const renderIfCurrent = () => {
        if (question.id !== currentId) return;
        renderResult();
        if (!isSolutionShown()) reveal($('checkResultContainer'));
    };
    
    question.checking = true;
    question.checkError = null;
    question.dailyNote = '';
    $('checkStatus').textContent = 'Checking your answer';
    // The result is with the question
    if (isSolutionShown()) showPart(false);
    renderIfCurrent();
    try {
        const result = await ExamApi.evaluateQuestion(examId, question.id, practice?.id);
        question.checkResult = result;
        if (result.record) window.ckbProgress.saveCheck(result.record);
        if (QuestionService.isSolved(question)) {
            if (practice) window.ckbProgress.markSolved(practice.id);
            if (round) {
                round = window.ckbRandom.markSolved(round);
                window.ckbRandom.save(round);
                findNextRound();
            }
            // Not awaited, the result of the check doesn't wait for it
            addDailyNote(question);
        }
    } catch (error) {
        console.error('Error checking the question:', error);
        if (error.status === 404) {
            leaveClosed();
            return;
        }
        question.checkError = error.message;
    }
    question.checking = false;
    renderIfCurrent();
    renderList();
    saveState();
    const message = QuestionService.describeResult(question);
    if (question.id !== currentId) UiUtils.showToast(`Question ${question.id}: ${message}`);
    else if (isSolutionShown()) UiUtils.showToast(message);
    else $('checkStatus').textContent = message;
}

// Tell when the checked question completed today's challenge
async function addDailyNote(question) {
    const result = question.checkResult;
    const id = practice ? practice.id : `${info.id}-${question.id}`;
    try {
        const daily = await window.ckbDaily.load();
        // The question may have been checked again in the meantime
        if (daily.question.id !== id || !daily.completed.has(daily.today) || question.checkResult !== result || question.checking) return;
        question.dailyNote = `Daily challenge completed. ${window.ckbDaily.formatStreak(daily.streak)}.`;
        if (question.id === currentId) QuestionService.renderDailyNote(question);
    } catch (error) {
        console.error('Error loading the daily challenge:', error);
    }
}

// --- Solution ---

const isSolutionShown = () => $('solutionPart')?.hidden === false;

function changeSolutionState(id, changes) {
    state.solutions[id] = { ...state.solutions[id], ...changes };
}

// Keep how far the question or its solution was read
function rememberPlace() {
    if (!$('questionPart') || (!isSolutionShown() && !state.solutions[currentId])) return;
    changeSolutionState(currentId, { [isSolutionShown() ? 'solutionTop' : 'questionTop']: $('questionContent').scrollTop });
}

/** Show the solution in the place of the question, or the question again. Both open where they were left. */
async function showPart(isSolution) {
    const id = currentId;
    if (isSolution !== isSolutionShown()) rememberPlace();
    $('questionPart').hidden = isSolution;
    $('solutionPart').hidden = !isSolution;
    $('solutionBtn').textContent = isSolution ? 'Hide solution' : 'Solution';
    changeSolutionState(id, { isShown: isSolution });
    saveState();
    
    const saved = state.solutions[id];
    const container = $('solutionContainer');
    if (isSolution && !container.childElementCount) {
        await window.ckbSolution.load(container, () => fetchSolution(id), {
            isOpen: isReview,
            saved,
            onChange: changes => {
                if (!state) return;
                changeSolutionState(id, changes);
                saveState();
            },
            onCopy: copyToRemoteDesktop
        });
        if (id !== currentId || !isSolutionShown()) return;
    }
    $('questionContent').scrollTop = saved[isSolution ? 'solutionTop' : 'questionTop'] || 0;
}

async function fetchSolution(id) {
    if (practice) return ExamApi.fetchSolution(practice.id, environment());
    answers = answers || window.ckbSplitAnswers(await ExamApi.fetchAnswers(examId));
    return answers.find(answer => answer.id === id)?.body;
}

// A button for practice and finished exams. During an exam it is only a line below the
// question, until the user has agreed once.
function renderSolutionEntry() {
    const isAgreed = Boolean(practice) || isReview || state.hasSolutions;
    $('solutionBtn').textContent = 'Solution';
    $('solutionBtn').hidden = !isAgreed;
    if (isAgreed) return;
    const link = el('button', 'solution-link', 'Stuck? Look at the solution');
    link.type = 'button';
    link.addEventListener('click', async () => {
        const isSure = await ask({
            title: 'Look at the solution during the exam?',
            text: 'The real exam has no solutions. Your score still counts every point, but it says less about how ready you are.\nThe solution starts with the idea only. You are asked this once per exam.',
            action: 'Show the solution',
            cancel: 'Keep trying'
        });
        if (!isSure) return;
        state.hasSolutions = true;
        link.remove();
        $('solutionBtn').hidden = false;
        showPart(true);
        // The link that had the focus is gone
        $('questionContent').focus({ focusVisible: false });
    });
    $('questionPart').append(link);
}

$('prevBtn').addEventListener('click', () => move(-1));
$('nextBtn').addEventListener('click', () => move(1));
$('nextQuestionBtn').addEventListener('click', () => {
    if (practice) openNextPractice();
    else if (currentId === questions[questions.length - 1].id) confirmEnd();
    else move(1);
});
$('flagQuestionBtn').addEventListener('click', () => {
    current().flagged = !current().flagged;
    renderFlag();
    renderList();
    saveState();
});
$('checkQuestionBtn').addEventListener('click', checkQuestion);
$('solutionBtn').addEventListener('click', () => {
    const isShown = !isSolutionShown();
    showPart(isShown);
    $('checkStatus').textContent = isShown ? 'The solution is shown' : 'The question is shown';
});
window.addEventListener('pagehide', () => {
    if (!state) return;
    rememberPlace();
    saveState();
});
setupCodeCopy($('questionContent'));

// --- Environment ---

const view = {
    // The desktop is of no use on a small screen
    environment: narrow.matches ? 'terminal' : readSetting(VIEW_KEY) || 'desktop',
    isQuestion: true, // Small screens show the question or the environment, not both
    isOpen: false,
    hasDesktop: false
};

function openEnvironment() {
    view.isOpen = true;
    updateView();
}

function updateView() {
    document.body.dataset.view = view.environment;
    document.body.classList.toggle('shows-question', view.isQuestion);
    const shown = narrow.matches && view.isQuestion ? 'question' : view.environment;
    document.querySelectorAll('#viewSwitch button').forEach(button => {
        button.setAttribute('aria-pressed', button.dataset.view === shown);
    });
    if (!view.isOpen || shown === 'question') return;
    if (view.environment === 'desktop') {
        if (!view.hasDesktop) connectDesktop();
    } else if (!Terminal.isOpen()) {
        Terminal.openTerminal($('terminal'), {
            showStatus: (message, type) => UiUtils.showConnectionStatus($('sshConnectionStatus'), message, type),
            onLeave: focusQuestion
        });
    }
}

function connectDesktop() {
    view.hasDesktop = true;
    connectToRemoteDesktop($('vnc-frame'), (message, type) => UiUtils.showConnectionStatus($('connectionStatus'), message, type));
}

function showView(name) {
    view.isQuestion = name === 'question';
    if (!view.isQuestion) {
        view.environment = name;
        if (!narrow.matches) saveSetting(VIEW_KEY, name);
    }
    updateView();
    if (view.isQuestion || !view.isOpen) return;
    focusEnvironment();
    if (name === 'terminal' && !narrow.matches && !practice && !isReview && !readSetting(NOTE_KEY)) {
        saveSetting(NOTE_KEY, 'shown');
        UiUtils.showToast('The real exam only has the desktop. This terminal is here because it is quicker to practice with.');
    }
}

function focusEnvironment() {
    if (view.environment === 'terminal') Terminal.focusTerminal();
    else $('vnc-frame').focus();
}

function focusQuestion() {
    if (narrow.matches) showView('question');
    $('questionContent').focus({ focusVisible: true });
}

$('viewSwitch').addEventListener('click', event => {
    const button = event.target.closest('button');
    if (button) showView(button.dataset.view);
});
narrow.addEventListener('change', updateView);
updateView();

document.addEventListener('keydown', event => {
    if (!event.ctrlKey || !event.shiftKey || !view.isOpen || document.querySelector('dialog[open]')) return;
    if (event.key === 'ArrowRight') {
        event.preventDefault();
        showView(view.environment);
    } else if (event.key === 'ArrowLeft') {
        event.preventDefault();
        focusQuestion();
    }
});

// --- Menu ---

// In the header on wide screens, or else in the menu
const fullscreenButtons = [$('fullscreenBtn'), $('fullscreenMenuBtn')];
fullscreenButtons.forEach(button => button.addEventListener('click', () => {
    if (UiUtils.isFullscreen()) UiUtils.exitFullscreen();
    else UiUtils.requestFullscreen(document.documentElement);
}));
['fullscreenchange', 'webkitfullscreenchange'].forEach(name => document.addEventListener(name, () => {
    fullscreenButtons.forEach(button => { button.textContent = UiUtils.isFullscreen() ? 'Leave full screen' : 'Full screen'; });
}));
$('fullscreenPanelBtn').addEventListener('click', () => {
    showView('desktop');
    UiUtils.requestFullscreen($('desktopContainer'));
});
$('reconnectVncBtn').addEventListener('click', () => {
    showView('desktop');
    connectDesktop();
});
$('resetPanelsBtn').addEventListener('click', () => window.ckbPanels.reset());

$('terminateSessionBtn').addEventListener('click', async () => {
    const isSure = await ask({
        title: 'Delete this session?',
        text: practice
            ? 'The cluster and everything you did on it are deleted. What you solved stays solved.\nTo practice something else, choose All questions instead. Another question on this cluster opens much faster than on a new one.'
            : isReview
                ? 'The environment and the details of your result are deleted. Your score stays in your history.'
                : 'The environment and everything you did in it are deleted, and you get no score.\nIf you want a score, choose End exam instead.',
        action: 'Delete session',
        danger: true
    });
    if (!isSure) return;
    showLoader('Deleting the session...');
    try {
        await ExamApi.terminateSession(examId);
        TimerService.stopTimer();
        forgetState();
        goTo(practice ? '/practice' : '/');
    } catch (error) {
        console.error('Error deleting the session:', error);
        hideLoader();
        tell({ title: 'The session could not be deleted', text: 'Please try again in a moment.' });
    }
});

// Everything is here, so the hint in exam.html isn't needed
clearTimeout(window.ckbLoadTimer);
$('loadAgainBtn').hidden = true;
load();
