/**
 * Question Service
 * Shows a question, the result of its check and the list of questions
 */

const { el, count } = window.ckbUi;

/** Turn the questions from the API into the ones the page works with */
function transformQuestions(data) {
    return (data?.questions || []).map(question => ({
        id: String(question.id),
        text: question.question || '',
        title: question.title || '',
        machine: question.machineHostname || '',
        namespace: question.namespace || '',
        concepts: question.concepts || [],
        checkResult: null,
        flagged: false
    }));
}

// Code that copies itself, see clipboard-service.js. It stays text, so that a part of it
// can be selected.
function toCopyCode(node) {
    node.classList.add('inline-code');
    node.tabIndex = 0;
    node.setAttribute('role', 'button');
    node.setAttribute('aria-label', `Copy ${node.textContent}`);
    node.title = 'Click to copy';
    return node;
}

function createFact(name, value) {
    const fact = el('div');
    const detail = el('dd');
    detail.append(value);
    fact.append(el('dt', '', name), detail);
    return fact;
}

/**
 * Show a question
 * @param {HTMLElement} container
 * @param {Object} question
 * @param {string} heading - Title above the question, can be empty
 */
function renderQuestion(container, question, heading) {
    const facts = el('dl', 'question-facts');
    if (question.machine) facts.append(createFact('First run', toCopyCode(el('code', '', `ssh ${question.machine}`))));
    if (question.namespace) facts.append(createFact('Namespace', toCopyCode(el('code', '', question.namespace))));
    
    const text = el('div', 'question-body');
    text.append(window.ckbMarkdown(question.text));
    text.querySelectorAll(':not(pre) > code').forEach(toCopyCode);
    
    const topics = el('p', 'question-topics', question.concepts.length ? `Topics: ${question.concepts.join(', ')}` : '');
    const result = el('div');
    result.id = 'checkResultContainer';
    // The name, the machine and the namespace stay when the solution takes the place of the question
    const questionPart = el('div');
    questionPart.id = 'questionPart';
    questionPart.append(text, topics, result);
    const solutionPart = el('section');
    solutionPart.id = 'solutionPart';
    solutionPart.hidden = true;
    const title = el('h2', '', 'Solution');
    title.id = 'solutionTitle';
    solutionPart.setAttribute('aria-labelledby', title.id);
    const solution = el('div');
    solution.id = 'solutionContainer';
    solutionPart.append(title, solution);
    
    container.replaceChildren(...[heading && el('h2', 'question-heading', heading), facts, questionPart, solutionPart].filter(Boolean));
    container.scrollTop = 0;
}

function createStep({ validAnswer, description, score, weightage }) {
    const item = el('li', validAnswer ? 'is-passed' : 'is-failed');
    const mark = el('span', 'check-mark', validAnswer ? '✓' : '✗');
    mark.setAttribute('aria-hidden', 'true');
    item.append(
        mark,
        el('span', 'visually-hidden', validAnswer ? 'Passed:' : 'Failed:'),
        el('span', 'check-description', description),
        el('span', 'check-score', `${score}/${weightage}`)
    );
    return item;
}

const isSolved = question => Boolean(question.checkResult) && question.checkResult.score === question.checkResult.possibleScore;

function createResult(question, extra) {
    if (question.checking) return el('p', 'check-note', 'Checking your answer. Some questions take up to a minute.');
    if (question.checkError) return el('p', 'check-note is-error', question.checkError);
    if (!question.checkResult) return '';
    
    const { score, possibleScore, verificationResults } = question.checkResult;
    const solved = isSolved(question);
    const box = el('section', `check-result ${solved ? 'is-solved' : ''}`);
    box.append(el('h2', '', solved ? `✓ Solved, ${score} of ${possibleScore} points` : `${score} of ${count(possibleScore, 'point')}`));
    const daily = el('p', 'check-daily', question.dailyNote || '');
    const steps = el('ul');
    steps.append(...verificationResults.map(createStep));
    box.append(daily, steps);
    if (!solved && !question.isFinal) box.append(el('p', 'check-hint', 'Fix the failed steps, then check again.'));
    if (extra) box.append(extra);
    return box;
}

/**
 * Show the result of the last check below the question, and the state on the button
 * @param {Object} question
 * @param {Node} [extra] - Shown at the end of the result
 */
function renderCheckState(question, extra) {
    document.getElementById('checkResultContainer').replaceChildren(createResult(question, extra));
    const button = document.getElementById('checkQuestionBtn');
    // Not disabled, that would take the keyboard focus away
    button.setAttribute('aria-disabled', Boolean(question.checking));
    button.textContent = question.checking ? 'Checking...' : question.checkResult ? 'Check again' : 'Check answer';
}

/** One sentence about the result, for screen readers */
function describeResult({ checkResult, checkError }) {
    if (checkError) return checkError;
    const failed = checkResult.verificationResults.filter(step => !step.validAnswer).length;
    return `${checkResult.score} of ${count(checkResult.possibleScore, 'point')}. ${failed ? `${count(failed, 'step')} failed.` : 'Solved.'}`;
}

// Add the line about the daily challenge to a result that is already shown
function renderDailyNote(question) {
    const note = document.querySelector('#checkResultContainer .check-daily');
    if (note) note.textContent = question.dailyNote;
    document.getElementById('checkStatus').textContent = question.dailyNote;
}

/** Fill the list of questions */
function renderQuestionList(questions, menu, currentId, onSelect) {
    menu.replaceChildren(...questions.map(question => {
        const button = el('button', 'dropdown-item');
        button.type = 'button';
        button.dataset.question = question.id;
        if (question.id === currentId) button.setAttribute('aria-current', 'true');
        button.append(el('span', 'item-number', question.id), el('span', 'item-title', question.title || `Question ${question.id}`));
        if (question.flagged) {
            const flag = el('span', 'item-flag', '⚑');
            flag.setAttribute('aria-hidden', 'true');
            flag.title = 'Flagged';
            button.append(flag, el('span', 'visually-hidden', 'Flagged'));
        }
        if (question.checkResult) {
            const { score, possibleScore } = question.checkResult;
            const badge = el('span', `item-score${isSolved(question) ? ' is-solved' : ''}`, `${isSolved(question) ? '✓ ' : ''}${score}/${possibleScore}`);
            button.append(badge);
        }
        button.addEventListener('click', () => onSelect(question.id));
        const item = el('li');
        item.append(button);
        return item;
    }));
}

export {
    transformQuestions,
    renderQuestion,
    renderCheckState,
    describeResult,
    renderDailyNote,
    renderQuestionList,
    isSolved
};
