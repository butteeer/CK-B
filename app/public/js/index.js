/**
 * Home page: exam list and exam details. Starting an exam is in session.js
 */
document.addEventListener('DOMContentLoaded', function() {
    const API = '/facilitator/api/v1';
    const LEVELS = ['Easy', 'Medium', 'Hard'];
    
    const $ = id => document.getElementById(id);
    const examGrid = $('examGrid');
    const categoryChips = $('categoryChips');
    const examSearch = $('examSearch');
    const examModal = new bootstrap.Modal($('examModal'));
    
    let labs = [];
    let activeCategory = 'All';
    let selectedLab = null;
    
    window.ckbSession.showBar();
    window.ckbDaily.watch(renderDaily, text => { $('dailyTimeLeft').textContent = text; });
    loadLabs();
    
    // Create an element with a class and text. Exam texts always go through
    // textContent, never innerHTML, because anyone can write an exam.
    function el(tag, className, text) {
        const node = document.createElement(tag);
        if (className) node.className = className;
        if (text !== undefined) node.textContent = text;
        return node;
    }
    
    const durationOf = lab => `${lab.examDurationInMinutes || 30} min`;
    const difficultyOf = lab => lab.difficulty || 'Medium';
    
    // --- Daily challenge ---
    
    function renderDaily(daily) {
        $('dailyWeek').hidden = !daily;
        $('dailyAction').hidden = !daily;
        $('dailyQuestion').classList.toggle('is-note', !daily);
        if (!daily) {
            // Keep the place of the band, so that the exams below don't jump
            $('dailyQuestion').textContent = "Today's challenge can't be loaded right now.";
            $('dailyMeta').replaceChildren();
            $('dailyHint').hidden = true;
            return;
        }
        const { today, question, completed, streak } = daily;
        const state = window.ckbDaily.stateOf(daily, today, question.id);
        
        $('dailyQuestion').textContent = question.title;
        const category = el('span', 'cat-tag', question.category);
        category.dataset.cat = question.category;
        $('dailyMeta').replaceChildren(category, createLevel(question.difficulty), el('span', '', question.topic));
        if (state === 'completed') $('dailyMeta').append(el('span', 'daily-done', '✓ Completed today'));
        // Solving it on another day doesn't count, so say what is left to do
        $('dailyHint').hidden = state !== 'solved';
        $('dailyHint').textContent = 'You solved this question before. Solve it again today to complete the challenge.';
        
        $('weekMarks').replaceChildren(...[6, 5, 4, 3, 2, 1, 0].map(ago => createDayMark(daily, window.ckbDaily.shiftDay(today, -ago))));
        $('dailyStreak').textContent = window.ckbDaily.formatStreak(streak);
        $('dailyLink').href = `/practice?question=${encodeURIComponent(question.id)}`;
        $('dailyLink').textContent = completed.has(today) ? 'Open the question' : "Solve today's challenge";
    }
    
    function createDayMark(daily, date) {
        const { formatDate, stateOf, STATE_TEXT } = window.ckbDaily;
        const day = daily.days.find(candidate => candidate.date === date);
        const state = stateOf(daily, date, day?.id);
        
        const letter = el('span', '', formatDate(date, { weekday: 'narrow' }));
        letter.setAttribute('aria-hidden', 'true');
        const mark = el('span', 'day-mark');
        mark.dataset.state = state;
        mark.setAttribute('aria-hidden', 'true');
        const label = `${formatDate(date, { weekday: 'long', month: 'long', day: 'numeric' })}: ${day || state ? STATE_TEXT[state] : 'no challenge'}`;
        const item = el('li', date === daily.today ? 'is-today' : '');
        item.title = label;
        item.append(letter, mark, el('span', 'visually-hidden', label));
        return item;
    }
    
    // --- Exam list ---
    
    async function loadLabs() {
        showGridNote('Loading exams...');
        try {
            const response = await fetch(`${API}/assements/`);
            if (!response.ok) throw new Error(`Status ${response.status}`);
            labs = await response.json();
        } catch (error) {
            console.error('Error loading exams:', error);
            showGridNote('The exams could not be loaded.', 'Try again', loadLabs);
            return;
        }
        
        renderChips();
        renderLabs();
        
        // Open the exam from a shared link
        const sharedId = new URLSearchParams(window.location.search).get('lab');
        const sharedLab = labs.find(lab => lab.id === sharedId);
        if (sharedLab) openLab(sharedLab);
    }
    
    function showGridNote(message, buttonText, onClick) {
        const note = el('div', 'grid-note', message);
        if (buttonText) {
            const button = el('button', 'btn btn-secondary', buttonText);
            button.addEventListener('click', onClick);
            note.append(el('br'), button);
        }
        examGrid.replaceChildren(note);
    }
    
    function renderChips() {
        const categories = ['All', ...new Set(labs.map(lab => lab.category))];
        categoryChips.replaceChildren(...categories.map(category => {
            const count = category === 'All' ? labs.length : labs.filter(lab => lab.category === category).length;
            const chip = el('button', 'chip', `${category} (${count})`);
            chip.type = 'button';
            chip.setAttribute('aria-pressed', category === activeCategory);
            chip.addEventListener('click', () => {
                activeCategory = category;
                [...categoryChips.children].forEach(other => other.setAttribute('aria-pressed', other === chip));
                renderLabs();
            });
            return chip;
        }));
    }
    
    function renderLabs() {
        const words = examSearch.value.toLowerCase().split(/\s+/).filter(Boolean);
        const matches = labs.filter(lab => {
            const text = `${lab.name} ${lab.description} ${lab.category} ${difficultyOf(lab)}`.toLowerCase();
            return (activeCategory === 'All' || lab.category === activeCategory) && words.every(word => text.includes(word));
        });
        
        if (matches.length === 0) {
            showGridNote('No exams match your search.', 'Show all exams', () => {
                examSearch.value = '';
                activeCategory = 'All';
                renderChips();
                renderLabs();
            });
            return;
        }
        examGrid.replaceChildren(...matches.map(createCard));
    }
    
    function createCard(lab) {
        const card = el('article', 'exam-card');
        card.dataset.cat = lab.category;
        
        const cover = el('div', 'exam-cover');
        cover.append(el('span', 'exam-code', lab.category));
        
        const openBtn = el('button', '', lab.name);
        openBtn.type = 'button';
        openBtn.addEventListener('click', () => openLab(lab));
        const title = el('h3');
        title.append(openBtn);
        
        const meta = el('div', 'exam-meta');
        meta.append(createLevel(difficultyOf(lab)), el('span', '', durationOf(lab)));
        
        const body = el('div', 'exam-card-body');
        body.append(title, el('p', '', lab.description || 'No description yet.'), meta);
        card.append(cover, body);
        return card;
    }
    
    function createLevel(difficulty) {
        const level = el('span', 'level');
        const bars = el('span', 'level-bars');
        bars.setAttribute('aria-hidden', 'true');
        LEVELS.forEach((_, index) => bars.append(el('i', index <= LEVELS.indexOf(difficulty) ? 'on' : '')));
        level.append(bars, difficulty);
        return level;
    }
    
    examSearch.addEventListener('input', renderLabs);
    
    // --- Exam details ---
    
    function openLab(lab) {
        selectedLab = lab;
        $('examModalContent').dataset.cat = lab.category;
        $('examModalCode').textContent = lab.category;
        $('examModalTitle').textContent = lab.name;
        $('examModalDescription').textContent = lab.description || 'No description yet.';
        $('noTimeLimit').checked = false;
        showTimeLimit();
        $('examModalDifficulty').replaceChildren(createLevel(difficultyOf(lab)));
        $('examModalSetup').textContent = lab.warmUpTimeInSeconds ? `About ${Math.ceil(lab.warmUpTimeInSeconds / 60)} min` : 'A few minutes';
        history.replaceState(null, '', `/?lab=${encodeURIComponent(lab.id)}`);
        examModal.show();
    }
    
    function showTimeLimit() {
        $('examModalTime').textContent = $('noTimeLimit').checked ? 'No limit' : durationOf(selectedLab);
    }
    
    $('noTimeLimit').addEventListener('change', showTimeLimit);
    
    $('examModal').addEventListener('hidden.bs.modal', () => history.replaceState(null, '', '/'));
    
    $('shareExamBtn').addEventListener('click', () => window.ckbShare({
        title: selectedLab.name,
        text: `${selectedLab.name}: a hands-on ${durationOf(selectedLab)} practice exam`,
        url: `${window.location.origin}/?lab=${encodeURIComponent(selectedLab.id)}`
    }));
    
    $('startExamBtn').addEventListener('click', async function() {
        this.disabled = true;
        examModal.hide();
        const body = { ...selectedLab, noTimeLimit: $('noTimeLimit').checked };
        await window.ckbSession.start({ name: selectedLab.name, path: '/exams/', body });
        this.disabled = false;
    });
});
