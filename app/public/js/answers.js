/**
 * Answers page: the solutions of all questions of a finished exam
 */
(function() {
    const API = '/facilitator/api/v1/exams';
    const $ = id => document.getElementById(id);
    const { el } = window.ckbUi;
    const examId = new URLSearchParams(window.location.search).get('id');
    
    function show(id) {
        ['pageLoader', 'errorMessage', 'answersContent'].forEach(other => { $(other).hidden = other !== id; });
    }
    
    function showError(text, canRetry) {
        $('errorText').textContent = text;
        $('retryButton').hidden = !canRetry;
        show('errorMessage');
    }
    
    async function load() {
        if (!examId) {
            showError('No exam was chosen. Open the answers from the results of an exam.', false);
            return;
        }
        show('pageLoader');
        try {
            const response = await fetch(`${API}/${examId}/answers`);
            if (response.status === 404) {
                showError('The session of this exam was deleted, and the answers went with it. The Practice page has solutions too.', false);
                return;
            }
            if (!response.ok) throw new Error(`Status ${response.status}`);
            render(await response.text());
        } catch (error) {
            console.error('Error loading the answers:', error);
            showError('CK-B could not be reached. Check that it is running, then try again.', true);
            return;
        }
        showName();
    }
    
    // The name and the titles are extra, the answers are there without them
    async function showName() {
        try {
            const [session, exam] = await Promise.all([`${API}/current?optional=true`, `${API}/${examId}/questions`].map(async address => {
                const response = await fetch(address);
                return response.ok ? response.json() : null;
            }));
            if (session?.id === examId && session.info?.name) {
                $('answersTitle').textContent = `Answers: ${session.info.name}`;
                document.title = `Answers: ${session.info.name} | CK-B`;
            }
            (exam?.questions || []).forEach(({ id, title, question }) => {
                const section = $(`question-${Number(id)}`);
                if (!section) return;
                if (title) {
                    section.querySelector('h2').textContent = `Question ${id}: ${title}`;
                    document.querySelector(`#answersList a[href="#question-${Number(id)}"] span`).textContent = title;
                }
                if (question) section.querySelector('h2').after(createQuestion(question));
            });
            // The questions take room, so what the address points to has moved
            openHash();
        } catch (error) {
            console.error('Error loading the exam name:', error);
        }
    }
    
    function render(markdown) {
        const answers = window.ckbSplitAnswers(markdown);
        $('markdownContent').replaceChildren(...(answers.length ? answers.map(createAnswer) : [createAnswer({ body: markdown })]));
        $('answersList').replaceChildren(...answers.map(answer => {
            const link = el('a');
            link.href = `#question-${answer.id}`;
            link.append(el('strong', '', answer.id), el('span', '', answer.title));
            const item = el('li');
            item.append(link);
            return item;
        }));
        document.querySelector('.answers-list').hidden = answers.length === 0;
        
        $('backToResultsBtn').href = `/results?id=${encodeURIComponent(examId)}`;
        show('answersContent');
        openHash();
    }
    
    function openHash() {
        if (/^#question-\d+$/.test(window.location.hash)) document.querySelector(window.location.hash)?.scrollIntoView();
    }
    
    // An answer is hard to follow without its question
    function createQuestion(text) {
        const details = el('details', 'answer-question');
        const content = el('div', 'solution-question');
        content.append(window.ckbMarkdown(text));
        window.ckbUi.addCopyButtons(content);
        details.append(el('summary', '', 'Read the question'), content);
        return details;
    }
    
    function createAnswer({ id, title, body }) {
        const section = el('section');
        const solution = el('div');
        if (id) {
            section.id = `question-${id}`;
            section.append(el('h2', '', `Question ${id}${title ? `: ${title}` : ''}`));
        }
        section.append(solution);
        window.ckbSolution.show(solution, body, { isOpen: true });
        return section;
    }
    
    $('retryButton').addEventListener('click', load);
    
    load();
})();
