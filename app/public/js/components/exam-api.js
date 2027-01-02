/**
 * Exam API Service
 * Handles all API interactions for the exam functionality
 */

const API = '/facilitator/api/v1';

/** Send a request and read the JSON answer. Errors carry the status of the response. */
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
        error.isExplained = Boolean(data?.message);
        throw error;
    }
    return data;
}

// Function to get exam ID from URL
const getExamId = () => new URLSearchParams(window.location.search).get('id');

const checkExamStatus = examId => request(`/exams/${examId}/status`);
const fetchExamData = examId => request(`/exams/${examId}/questions`);
const fetchCurrentExamInfo = () => request('/exams/current');
const fetchExamResult = async examId => (await request(`/exams/${examId}/result`)).data;
const evaluateExam = examId => request(`/exams/${examId}/evaluate`, {});
// The environment is "vm" or "containers", see environment.js
const fetchPracticeQuestions = environment => request(`/practice/questions?environment=${environment}`);

// Function to delete a session. One that is already gone is fine too.
async function terminateSession(examId) {
    try {
        await request(`/exams/${examId}/terminate`, {});
    } catch (error) {
        if (error.status !== 404) throw error;
    }
}

// Another tab can open a different practice question in the same session. The server only
// knows its number, which can be the same, so it would check or replace the wrong one.
async function requirePractice(examId, practiceId) {
    const { id, info } = await fetchCurrentExamInfo();
    if (id === examId && info?.practice?.id === practiceId) return;
    const error = new Error('The question is not open anymore');
    error.status = 404;
    throw error;
}

// Function to evaluate a single question without ending the exam.
// practiceId is only needed for a practice question.
async function evaluateQuestion(examId, questionId, practiceId) {
    try {
        if (practiceId) await requirePractice(examId, practiceId);
        return await request(`/exams/${examId}/questions/${encodeURIComponent(questionId)}/evaluate`, {});
    } catch (error) {
        if (!error.isExplained) error.message = 'Your answer could not be checked. Please try again in a moment.';
        throw error;
    }
}

// Function to get the solution of a practice question as Markdown
const fetchSolution = async (practiceId, environment) => (
    (await request(`/practice/questions/${encodeURIComponent(practiceId)}/solution?environment=${environment}`)).solution
);

// Function to get the solutions of all questions of an exam as one Markdown text
async function fetchAnswers(examId) {
    const response = await fetch(`${API}/exams/${examId}/answers`);
    if (!response.ok) throw new Error(`Status ${response.status}`);
    return response.text();
}

// Function to prepare another practice question on the same cluster, in the place of
// the open one. Resolves when the environment is ready.
async function changePracticeQuestion(examId, openId, { practiceId, environment }, onProgress) {
    try {
        await requirePractice(examId, openId);
        await request(`/practice/${examId}/question`, { questionId: practiceId, environment });
    } catch (error) {
        if (!error.isExplained) error.message = 'The question could not be prepared. Please try again.';
        throw error;
    }
    while (true) {
        await new Promise(resolve => setTimeout(resolve, 1000));
        // A short connection problem should not end the wait
        const { status, setup } = await checkExamStatus(examId).catch(() => ({}));
        if (setup) onProgress(setup);
        if (status === 'READY') return;
        if (status === 'PREPARATION_FAILED') {
            const error = new Error(`${setup?.problem || 'Something went wrong while the environment was prepared.'} You can try it again at the top of the next page.`);
            error.isFinal = true;
            throw error;
        }
    }
}

// Function to get VNC info
async function getVncInfo() {
    const response = await fetch('/api/vnc-info');
    if (!response.ok) throw new Error(`Status ${response.status}`);
    return response.json();
}

// Function to track exam events. The exam goes on when it fails.
async function trackExamEvent(examId, events) {
    try {
        await request(`/exams/${examId}/events`, { events });
    } catch (error) {
        console.error('Error tracking an exam event:', error);
    }
}

export {
    getExamId,
    checkExamStatus,
    fetchExamData,
    fetchCurrentExamInfo,
    fetchExamResult,
    evaluateExam,
    evaluateQuestion,
    fetchPracticeQuestions,
    fetchSolution,
    fetchAnswers,
    changePracticeQuestion,
    terminateSession,
    getVncInfo,
    trackExamEvent
};
