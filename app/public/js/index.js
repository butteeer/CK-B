/**
 * Home page: exam list, exam details, and starting an exam
 */
document.addEventListener('DOMContentLoaded', function() {
    const API = '/facilitator/api/v1';
    const LEVELS = ['Easy', 'Medium', 'Hard'];
    const RESULT_STATES = ['EVALUATING', 'EVALUATED'];
    
    const $ = id => document.getElementById(id);
    const examGrid = $('examGrid');
    const categoryChips = $('categoryChips');
    const examSearch = $('examSearch');
    const examModal = new bootstrap.Modal($('examModal'));
    const activeExamModal = new bootstrap.Modal($('activeExamModal'));
    
    let labs = [];
    let activeCategory = 'All';
    let selectedLab = null;
    let activeExam = null;
    
    showCurrentSession();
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
        $('examModalTime').textContent = durationOf(lab);
        $('examModalDifficulty').replaceChildren(createLevel(difficultyOf(lab)));
        $('examModalSetup').textContent = lab.warmUpTimeInSeconds ? `About ${Math.ceil(lab.warmUpTimeInSeconds / 60)} min` : 'A few minutes';
        history.replaceState(null, '', `/?lab=${encodeURIComponent(lab.id)}`);
        examModal.show();
    }
    
    $('examModal').addEventListener('hidden.bs.modal', () => history.replaceState(null, '', '/'));
    
    $('shareExamBtn').addEventListener('click', () => window.ckbShare({
        title: selectedLab.name,
        text: `${selectedLab.name}: a hands-on ${durationOf(selectedLab)} practice exam`,
        url: `${window.location.origin}/?lab=${encodeURIComponent(selectedLab.id)}`
    }));
    
    // --- Current session ---
    
    // Returns the current exam, or null when there is none
    async function fetchCurrentExam() {
        const response = await fetch(`${API}/exams/current`);
        if (response.status === 404) return null;
        if (!response.ok) throw new Error(`Status ${response.status}`);
        return response.json();
    }
    
    async function showCurrentSession() {
        let exam = null;
        try {
            exam = await fetchCurrentExam();
        } catch (error) {
            console.error('Error checking the current exam:', error);
        }
        if (!exam || !exam.id) return;
        
        const name = exam.info?.name || 'Unnamed exam';
        if (exam.status === 'PREPARING' || exam.status === 'CREATED') {
            waitForExam(exam.id, name);
            return;
        }
        
        const hasResults = RESULT_STATES.includes(exam.status);
        const failed = exam.status === 'PREPARATION_FAILED';
        $('sessionState').textContent = failed ? 'Setup failed, start it again:' : hasResults ? 'Finished:' : 'In progress:';
        $('sessionOpen').hidden = failed;
        $('sessionName').textContent = name;
        $('sessionOpen').href = `/exam.html?id=${exam.id}`;
        $('sessionResults').href = `/results?id=${exam.id}`;
        $('sessionResults').hidden = !hasResults;
        $('sessionBar').hidden = false;
    }
    
    // --- Starting an exam ---
    
    $('startExamBtn').addEventListener('click', async function() {
        this.disabled = true;
        try {
            activeExam = await fetchCurrentExam();
        } catch (error) {
            // Go ahead, the server refuses a second exam anyway
            console.error('Error checking the current exam:', error);
            activeExam = null;
        }
        this.disabled = false;
        examModal.hide();
        
        if (activeExam && activeExam.id) {
            $('activeExamName').textContent = activeExam.info?.name || 'Another exam';
            activeExamModal.show();
        } else {
            startLab(selectedLab);
        }
    });
    
    $('continueSessionBtn').addEventListener('click', () => {
        window.location.href = `/exam.html?id=${activeExam.id}`;
    });
    
    $('terminateAndProceedBtn').addEventListener('click', async () => {
        activeExamModal.hide();
        showOverlay(activeExam.info?.name || '', 'Ending the open exam...');
        try {
            const response = await fetch(`${API}/exams/${activeExam.id}/terminate`, { method: 'POST' });
            if (!response.ok) throw new Error(`Status ${response.status}`);
        } catch (error) {
            console.error('Error ending the open exam:', error);
            hideOverlay();
            alert('The open exam could not be ended. Please try again.');
            return;
        }
        $('sessionBar').hidden = true;
        startLab(selectedLab);
    });
    
    async function startLab(lab) {
        showOverlay(lab.name, 'Starting the environment...');
        let exam;
        try {
            const response = await fetch(`${API}/exams/`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ ...lab, userAgent: navigator.userAgent })
            });
            if (!response.ok) throw new Error(`Status ${response.status}`);
            exam = await response.json();
        } catch (error) {
            console.error('Error starting the exam:', error);
            hideOverlay();
            alert('The exam could not be started. Please try again.');
            return;
        }
        waitForExam(exam.id, lab.name);
    }
    
    // Poll until the environment is ready, then open the exam
    async function waitForExam(examId, name) {
        const startTime = Date.now();
        showOverlay(name, 'Preparing the environment...');
        
        while (true) {
            try {
                const response = await fetch(`${API}/exams/${examId}/status`);
                if (response.status === 404) {
                    // The exam was ended from another tab
                    hideOverlay();
                    return;
                }
                if (!response.ok) throw new Error(`Status ${response.status}`);
                const data = await response.json();
                
                if (data.status === 'READY') {
                    $('progressBar').style.width = '100%';
                    $('loadingMessage').textContent = 'Ready. Opening your exam...';
                    window.location.href = `/exam.html?id=${examId}`;
                    return;
                }
                if (data.status === 'PREPARATION_FAILED') {
                    hideOverlay();
                    alert('The environment could not be prepared. Please start the exam again.');
                    return;
                }
                
                const elapsed = (Date.now() - startTime) / 1000;
                const progress = Math.min((elapsed / (data.warmUpTimeInSeconds || 30)) * 100, 95);
                $('progressBar').style.width = `${progress}%`;
                $('loadingMessage').textContent = 'Preparing the environment...';
            } catch (error) {
                console.error('Error checking the exam status:', error);
                $('loadingMessage').textContent = 'Connection problem. Trying again...';
            }
            await new Promise(resolve => setTimeout(resolve, 1000));
        }
    }
    
    function showOverlay(name, message) {
        $('examInfo').textContent = name;
        $('loadingMessage').textContent = message;
        $('progressBar').style.width = '0';
        $('loadingOverlay').style.display = 'flex';
    }
    
    function hideOverlay() {
        $('loadingOverlay').style.display = 'none';
    }
});
