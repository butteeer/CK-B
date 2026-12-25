/**
 * Exam API Service
 * Handles all API interactions for the exam functionality
 */

// Function to get exam ID from URL
function getExamId() {
    // Extract exam ID from URL parameters
    const urlParams = new URLSearchParams(window.location.search);
    const examId = urlParams.get('id');
    
    if (!examId) {
        console.error('No exam ID found in URL');
        alert('Error: No exam ID provided. Please return to the dashboard.');
        // redirect to dashboard
        window.location.href = '/';
    }
    
    return examId;
}

// Function to check exam status
function checkExamStatus(examId) {
    return fetch(`/facilitator/api/v1/exams/${examId}/status`)
        .then(response => {
            if (!response.ok) {
                throw new Error(`HTTP error! Status: ${response.status}`);
            }
            return response.json();
        })
        .then(data => {
            return data.status || null;
        });
}

// Function to fetch exam data
function fetchExamData(examId) {
    const apiUrl = `/facilitator/api/v1/exams/${examId}/questions`;
    
    return fetch(apiUrl)
        .then(response => {
            if (!response.ok) {
                throw new Error(`HTTP error! Status: ${response.status}`);
            }
            return response.json();
        })
        .then(data => {
            return data;
        })
        .catch(error => {
            console.error('Error loading exam questions:', error);
            throw error; // Re-throw to be handled by the calling function
        });
}

// Function to fetch current exam information
function fetchCurrentExamInfo() {
    return fetch('/facilitator/api/v1/exams/current')
        .then(response => {
            if (!response.ok) {
                throw new Error(`HTTP error! Status: ${response.status}`);
            }
            return response.json();
        })
        .then(data => {
            return data;
        });
}

// Function to evaluate exam
function evaluateExam(examId) {
    return fetch(`/facilitator/api/v1/exams/${examId}/evaluate`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json'
        }
    })
    .then(response => {
        if (!response.ok) {
            throw new Error(`HTTP error! Status: ${response.status}`);
        }
        return response.json();
    });
}

// Function to evaluate a single question without ending the exam
function evaluateQuestion(examId, questionId) {
    return fetch(`/facilitator/api/v1/exams/${examId}/questions/${encodeURIComponent(questionId)}/evaluate`, {
        method: 'POST'
    })
    .then(async response => {
        // Error pages from the proxy are not JSON
        const data = await response.json().catch(() => ({}));
        if (!response.ok) {
            throw new Error(data.message || 'The question could not be checked. Please try again.');
        }
        return data;
    });
}

// Function to list all practice questions
function fetchPracticeQuestions() {
    return fetch('/facilitator/api/v1/practice/questions').then(response => {
        if (!response.ok) throw new Error(`HTTP error! Status: ${response.status}`);
        return response.json();
    });
}

// Function to get the solution of a practice question as Markdown
function fetchSolution(practiceId) {
    return fetch(`/facilitator/api/v1/practice/questions/${encodeURIComponent(practiceId)}/solution`).then(async response => {
        if (!response.ok) throw new Error(`HTTP error! Status: ${response.status}`);
        return (await response.json()).solution;
    });
}

// Function to prepare another practice question on the same cluster.
// Resolves when the environment is ready.
async function changePracticeQuestion(examId, practiceId) {
    const response = await fetch(`/facilitator/api/v1/practice/${examId}/question`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ questionId: practiceId })
    });
    if (!response.ok) {
        const data = await response.json().catch(() => ({}));
        throw new Error(data.message || 'The question could not be prepared. Please try again.');
    }
    while (true) {
        await new Promise(resolve => setTimeout(resolve, 1000));
        // A short connection problem should not end the wait
        const status = await checkExamStatus(examId).catch(() => null);
        if (status === 'READY') return;
        if (status === 'PREPARATION_FAILED') {
            throw new Error('The environment could not be prepared. End this session and start the question again.');
        }
    }
}

// Function to terminate session
function terminateSession(examId) {
    return fetch(`/facilitator/api/v1/exams/${examId}/terminate`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json'
        }
    })
    .then(response => {
        if (!response.ok) {
            throw new Error(`HTTP error! Status: ${response.status}`);
        }
        return response.json();
    });
}

// Function to get VNC info
function getVncInfo() {
    return fetch('/api/vnc-info')
        .then(response => response.json())
        .catch(error => {
            console.error('Error fetching VNC info:', error);
            throw error;
        });
}

// Function to track exam events
function trackExamEvent(examId, events) {
    return fetch(`/facilitator/api/v1/exams/${examId}/events`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json'
        },
        body: JSON.stringify({ events })
    })
    .then(response => {
        if (!response.ok) {
            throw new Error(`HTTP error! Status: ${response.status}`);
        }
        return response.json();
    })
    .catch(error => {
        console.error('Error tracking exam event:', error);
        // Don't throw error to avoid disrupting exam flow
        // But still log it for debugging
    });
}

// Function to submit user feedback
function submitFeedback(examId, feedbackData) {
    return fetch(`/facilitator/api/v1/exams/metrics/${examId}`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json'
        },
        body: JSON.stringify(feedbackData)
    })
    .then(response => {
        if (!response.ok) {
            throw new Error(`HTTP error! Status: ${response.status}`);
        }
        return response.json();
    })
    .catch(error => {
        console.error('Error submitting feedback:', error);
        throw error; // Re-throw to be handled by the calling function
    });
}

// Export the API functions
export {
    getExamId,
    checkExamStatus,
    fetchExamData,
    fetchCurrentExamInfo,
    evaluateExam,
    evaluateQuestion,
    fetchPracticeQuestions,
    fetchSolution,
    changePracticeQuestion,
    terminateSession,
    getVncInfo,
    trackExamEvent,
    submitFeedback
}; 