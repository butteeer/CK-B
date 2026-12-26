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
