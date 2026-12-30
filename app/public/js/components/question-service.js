/**
 * Question Service
 * Handles question display and navigation
 */

// Turn the text of a question into HTML. All text is escaped, because anyone can
// write a question. Markdown code, bold and italic text are supported.
function processQuestionContent(content) {
    // Odd parts are the insides of ``` fences
    return content.split(/^```.*\n([\s\S]*?)^```[ \t]*$/m).map((part, index) => {
        if (index % 2 === 1) {
            return `<pre class="question-code">${escapeHtml(part.trimEnd())}</pre>`;
        }
        // Odd pieces are inline code
        return part.trim().split(/`([^`\n]+)`/).map((text, pieceIndex) => {
            if (pieceIndex % 2 === 1) {
                return `<span class="inline-code">${escapeHtml(text)}</span>`;
            }
            return escapeHtml(text)
                .replace(/\*\*([^*\n]+)\*\*/g, '<strong>$1</strong>')
                .replace(/\*([^*\s][^*\n]*)\*/g, '<em>$1</em>')
                .replace(/\n/g, '<br>');
        }).join('');
    }).join('');
}

// Escape text for use in HTML
function escapeHtml(text) {
    const div = document.createElement('div');
    div.textContent = text;
    return div.innerHTML;
}

// Generate the HTML for the outcome of a question check
function generateCheckResult(question) {
    if (question.checking) {
        return '<div class="alert alert-info mb-3">Checking your answer. This can take a minute for some questions.</div>';
    }
    
    if (question.checkError) {
        return `<div class="alert alert-warning mb-3">${escapeHtml(question.checkError)}</div>`;
    }
    
    if (!question.checkResult) {
        return '';
    }
    
    const { score, possibleScore, verificationResults } = question.checkResult;
    const items = verificationResults.map(result => `
        <li class="${result.validAnswer ? 'text-success' : 'text-danger'}">
            <span class="check-mark" aria-hidden="true">${result.validAnswer ? '✓' : '✗'}</span>
            <span class="visually-hidden">${result.validAnswer ? 'Passed:' : 'Failed:'}</span>
            <span class="check-description">${escapeHtml(result.description)}</span>
            <span class="check-score">${result.score}/${result.weightage}</span>
        </li>
    `).join('');
    
    return `
        <div class="check-result mb-3">
            <div class="check-result-title">Score: ${score}/${possibleScore}${question.practice && score === possibleScore ? ' - solved' : ''}</div>
            <p class="check-daily">${escapeHtml(question.dailyNote || '')}</p>
            <ul>${items}</ul>
        </div>
    `;
}

// Show the current check state of a question in the rendered question content
function renderCheckState(question) {
    const resultContainer = document.getElementById('checkResultContainer');
    const checkBtn = document.getElementById('checkQuestionBtn');
    if (!resultContainer || !checkBtn) return;
    
    resultContainer.innerHTML = generateCheckResult(question);
    checkBtn.disabled = Boolean(question.checking);
    checkBtn.textContent = question.checking ? 'Checking...' : (question.checkResult ? 'Check again' : 'Check answer');
}

// Add the line about the daily challenge to a result that is already shown. Only this
// line changes, so screen readers don't read the whole result again.
function renderDailyNote(question) {
    const note = document.querySelector('#checkResultContainer .check-daily');
    if (note) note.textContent = question.dailyNote;
}

// Generate question content HTML
function generateQuestionContent(question) {
    try {
        // Get original data
        const originalData = question.originalData || {};
        const machineHostname = originalData.machineHostname || 'N/A';
        const namespace = originalData.namespace || 'N/A';
        const concepts = originalData.concepts || [];
        
        // Format question content with improved styling
        const formattedQuestionContent = processQuestionContent(question.content);
        
        const flagButton = `
                        <button class="btn btn-flag" aria-pressed="${question.flagged}" id="flagQuestionBtn">
                            <svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" fill="currentColor" class="bi bi-flag${question.flagged ? '-fill' : ''}" viewBox="0 0 16 16">
                                <path d="M14.778.085A.5.5 0 0 1 15 .5V8a.5.5 0 0 1-.314.464L14.5 8l.186.464-.003.001-.006.003-.023.009a12.435 12.435 0 0 1-.397.15c-.264.095-.631.223-1.047.35-.816.252-1.879.523-2.71.523-.847 0-1.548-.28-2.158-.525l-.028-.01C7.68 8.71 7.14 8.5 6.5 8.5c-.7 0-1.638.23-2.437.477A19.626 19.626 0 0 0 3 9.342V15.5a.5.5 0 0 1-1 0V.5a.5.5 0 0 1 1 0v.282c.226-.079.496-.17.79-.26C4.606.272 5.67 0 6.5 0c.84 0 1.524.277 2.121.519l.043.018C9.286.788 9.828 1 10.5 1c.7 0 1.638-.23 2.437-.477a19.587 19.587 0 0 0 1.349-.476l.019-.007.004-.002h.001"/>
                            </svg>
                            ${question.flagged ? 'Flagged' : 'Flag'}
                        </button>`;

        // Create formatted content with minimal layout
        return `
            <div class="question-layout">
                ${question.practice ? `<h1 class="practice-title">${escapeHtml(question.practice.title)}</h1>` : ''}
                <dl class="question-facts">
                    <div><dt>Solve on</dt><dd><span class="inline-code" title="Click to copy">ssh ${machineHostname}</span></dd></div>
                    <div><dt>Namespace</dt><dd><span class="inline-code" title="Click to copy">${namespace}</span></dd></div>
                    <div><dt>Topics</dt><dd>${concepts.join(', ')}</dd></div>
                </dl>
                
                <div class="question-body">
                    ${formattedQuestionContent}
                    <div id="checkResultContainer" class="mt-3" aria-live="polite"></div>
                    <div id="solutionContainer" class="solution" hidden></div>
                </div>
                
                <div class="action-buttons-container">
                    <div class="d-flex flex-wrap gap-2">
                        ${question.practice ? '<button class="btn btn-secondary" id="solutionBtn">Solution</button>' : flagButton}
                        <button class="btn btn-primary" id="checkQuestionBtn">Check answer</button>
                        <button class="btn btn-secondary" id="nextQuestionBtn">
                            Next
                            <svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" fill="currentColor" class="bi bi-arrow-right" viewBox="0 0 16 16">
                                <path fill-rule="evenodd" d="M1 8a.5.5 0 0 1 .5-.5h11.793l-3.147-3.146a.5.5 0 0 1 .708-.708l4 4a.5.5 0 0 1 0 .708l-4 4a.5.5 0 0 1-.708-.708L13.293 8.5H1.5A.5.5 0 0 1 1 8z"/>
                            </svg>
                        </button>
                    </div>
                </div>
            </div>
        `;
    } catch (error) {
        console.error('Error generating question content:', error);
        return '<div class="alert alert-danger">Error displaying question content. Please try refreshing the page.</div>';
    }
}

// Transform API response to question objects
function transformQuestionsFromApi(data) {
    if (data.questions && Array.isArray(data.questions)) {
        // Transform the questions to match our expected format
        return data.questions.map(q => ({
            id: q.id,
            content: q.question || '', // Map 'question' field to 'content'
            title: `Question ${q.id}`,  // Create a title from the ID
            originalData: q, // Keep original data for reference if needed
            flagged: false // Add flagged status property
        }));
    }
    return [];
}

// Update question dropdown
function updateQuestionDropdown(questionsArray, dropdownMenu, currentId, onQuestionSelect) {
    // Clear existing dropdown items
    dropdownMenu.innerHTML = '';
    
    // Add items for each question
    questionsArray.forEach((question) => {
        const li = document.createElement('li');
        const a = document.createElement('a');
        a.className = 'dropdown-item';
        a.href = '#';
        a.dataset.question = question.id;
        a.textContent = `Question ${question.id}`;
        
        // Add the score if the question has been checked
        if (question.checkResult) {
            const { score, possibleScore } = question.checkResult;
            const scoreBadge = document.createElement('span');
            scoreBadge.className = `badge ms-2 ${score === possibleScore ? 'bg-success' : score > 0 ? 'text-bg-warning' : 'bg-danger'}`;
            scoreBadge.textContent = `${score}/${possibleScore}`;
            a.appendChild(scoreBadge);
        }
        
        // Add flag icon if question is flagged
        if (question.flagged) {
            const flagIcon = document.createElement('span');
            flagIcon.className = 'flag-icon ms-2';
            flagIcon.innerHTML = '<svg xmlns="http://www.w3.org/2000/svg" width="12" height="12" fill="currentColor" class="bi bi-flag-fill text-warning" viewBox="0 0 16 16"><path d="M14.778.085A.5.5 0 0 1 15 .5V8a.5.5 0 0 1-.314.464L14.5 8l.186.464-.003.001-.006.003-.023.009a12.435 12.435 0 0 1-.397.15c-.264.095-.631.223-1.047.35-.816.252-1.879.523-2.71.523-.847 0-1.548-.28-2.158-.525l-.028-.01C7.68 8.71 7.14 8.5 6.5 8.5c-.7 0-1.638.23-2.437.477A19.626 19.626 0 0 0 3 9.342V15.5a.5.5 0 0 1-1 0V.5a.5.5 0 0 1 1 0v.282c.226-.079.496-.17.79-.26C4.606.272 5.67 0 6.5 0c.84 0 1.524.277 2.121.519l.043.018C9.286.788 9.828 1 10.5 1c.7 0 1.638-.23 2.437-.477a19.587 19.587 0 0 0 1.349-.476l.019-.007.004-.002h.001"/></svg>';
            a.appendChild(flagIcon);
        }
        
        // Add click event
        a.addEventListener('click', function(e) {
            e.preventDefault();
            const clickedQuestionId = this.dataset.question;
            if (onQuestionSelect) {
                onQuestionSelect(clickedQuestionId);
            }
        });
        
        li.appendChild(a);
        dropdownMenu.appendChild(li);
    });
}

export {
    processQuestionContent,
    generateQuestionContent,
    renderCheckState,
    renderDailyNote,
    transformQuestionsFromApi,
    updateQuestionDropdown
}; 