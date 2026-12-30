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
            (exam?.questions || []).filter(question => question.title).forEach(question => {
                const link = document.querySelector(`#answersList a[href="#question-${Number(question.id)}"] span`);
                if (link) link.textContent = question.title;
            });
        } catch (error) {
            console.error('Error loading the exam name:', error);
        }
    }
    
    function render(markdown) {
        const answers = window.ckbSplitAnswers(markdown);
        $('markdownContent').replaceChildren(...(answers.length ? answers.map(createAnswer) : [window.ckbMarkdown(markdown)]));
        $('answersList').replaceChildren(...answers.map(answer => {
            const link = el('a');
            link.href = `#question-${answer.id}`;
            link.append(el('strong', '', answer.id), el('span', '', answer.title));
            const item = el('li');
            item.append(link);
            return item;
        }));
        document.querySelector('.answers-list').hidden = answers.length === 0;
        
        // Most blocks don't name their language, and it would guess ones like C# or Swift
        window.hljs?.configure({ languages: ['bash', 'yaml', 'json'] });
        if (window.hljs) document.querySelectorAll('.markdown-content pre code').forEach(block => window.hljs.highlightElement(block));
        window.ckbUi.addCopyButtons($('markdownContent'));
        $('backToResultsBtn').href = `/results?id=${encodeURIComponent(examId)}`;
        show('answersContent');
        if (/^#question-\d+$/.test(window.location.hash)) document.querySelector(window.location.hash)?.scrollIntoView();
    }
    
    function createAnswer({ id, title, body }) {
        const section = el('section');
        section.id = `question-${id}`;
        section.append(el('h2', '', `Question ${id}${title ? `: ${title}` : ''}`), window.ckbMarkdown(body));
        return section;
    }
    
    $('retryButton').addEventListener('click', load);
    
    load();
})();
