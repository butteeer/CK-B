# CK-B Simulator: exam.html Functionality Documentation

This document provides a detailed technical overview of the `exam.html` file, focusing on its structure, interactions, and API calls.

## Table of Contents

1. [HTML Structure](#html-structure)
2. [Functionality Overview](#functionality-overview)
3. [Component Interactions](#component-interactions)
4. [API Integration](#api-integration)
5. [Event Handlers](#event-handlers)
6. [State Management](#state-management)
7. [Error Handling](#error-handling)

## HTML Structure

The `exam.html` file serves as the main exam interface for the CK-B Simulator. Here's a detailed breakdown of its structure:

### 1. Head Section
```html
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Exam | CK-B</title>
    <link rel="icon" href="/assets/favicon.svg" type="image/svg+xml">
    <!-- External Dependencies -->
    <link href="https://fonts.googleapis.com/css2?family=Figtree:wght@400;500;600;700;800&family=JetBrains+Mono:wght@400;500;600;700&display=swap" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/bootstrap@5.3.2/dist/css/bootstrap.min.css" rel="stylesheet">
    <link href="https://cdn.jsdelivr.net/npm/xterm@5.3.0/css/xterm.min.css" rel="stylesheet">
    <!-- Custom CSS -->
    <link rel="stylesheet" href="/css/theme.css">
    <link rel="stylesheet" href="/css/exam.css">
</head>
```

### 2. Body Components

#### Loader Component
```html
<div class="loader" id="pageLoader">
    <div class="loader-spinner" aria-hidden="true"></div>
    <p id="pageLoaderText" role="status">Loading...</p>
    <button type="button" class="btn-custom btn-outline" id="loadAgainBtn" onclick="window.location.reload()" hidden>Load again</button>
</div>
```
- **Purpose**: Displays during initial page load, environment setup, and while the exam is ended
- **State Management**: Controlled by `showLoader(text)` and `hideLoader()` functions
- **Slow Scripts**: A small script in the page offers "Load again" when `exam.js` did not start after 15 seconds

#### Header Section
```html
<header class="header">
    <div class="header-start">
        <span class="header-title">CK-B</span>
        <span class="mode-badge" id="modeBadge" hidden>Finished</span>
        <h1 class="header-name" id="examName"></h1>
        <div class="timer" id="examTimer" role="timer" hidden><!-- Time left --></div>
    </div>
    <div class="switch switch-dark" id="viewSwitch" role="group" aria-label="What to work in">
        <!-- Question (small screens only), Desktop, Terminal -->
    </div>
    <div class="header-controls">
        <!-- Kubernetes docs, Full screen, "More" menu, End exam -->
    </div>
</header>
```
- **Timer Display**: Shows remaining exam time, hidden without a time limit
- **View Switch**: Changes between the desktop and the terminal
- **Controls**: The most used actions are buttons, the others are in the "More" menu

#### Toast Stack
```html
<div class="toast-stack" id="toastStack" role="status"></div>
```
- **Purpose**: Displays notifications below the header, like the time that is left
- **Dynamic Content**: `showToast()` adds a notice and removes it after a few seconds

#### Main Container
```html
<main class="main-container" id="mainContainer">
    <!-- Question Panel -->
    <section class="question-panel" id="questionPanel" aria-label="Question">
        <!-- Question navigation, content and buttons -->
    </section>
    
    <!-- Resizable Divider -->
    <div class="panel-divider" id="panelDivider" role="separator" aria-orientation="vertical" aria-label="Width of the question" tabindex="0"></div>
    
    <!-- Environment Panel -->
    <section class="work-panel" id="workPanel" aria-label="Environment">
        <!-- Desktop (VNC) and terminal containers -->
    </section>
</main>
```
- **Split Layout**: Questions and environment panels
- **Resizable**: Adjustable panel sizes, by mouse, touch or arrow keys
- **Dual Interface**: VNC and terminal options
- **Small Screens**: Up to a width of 760 px only one panel is shown at a time

#### Dialogs
The page has no dialogs in its HTML. `ckbUi.ask()` and `ckbUi.tell()` in `js/ui.js` create a native `<dialog class="ckb-dialog">` when one is needed:
- **Start**: Facts and rules of a new exam, with "Start exam" and "Not now"
- **Continue**: Shown when the page of a running exam is opened again
- **End**: Says how many questions are checked, solved and flagged before the exam is scored
- **Finished**: Offers the results or a look at the work in the environment

## Functionality Overview

The `exam.html` file provides the core exam interface for the CK-B Simulator. Here's a detailed breakdown of its functionality:

### 1. Exam Interface Components

#### Header Controls
1. **View Switch**
   - Desktop or terminal
   - Question as a third view on small screens

2. **Buttons**
   - Kubernetes docs and full screen, in the "More" menu on narrower screens
   - End exam, or "All questions" when practicing, or "See results" for a finished exam

3. **More Menu**
   - Reconnect the desktop, desktop on full screen, reset the panel sizes
   - Rules of the real exams and help on GitHub
   - Start this question over (practice only)
   - Delete this session

#### Main Interface
1. **Question Panel**
   - Question navigation
   - Question content display
   - Flags and progress in the question list
   - Check of a single answer
   - Solution (practice and finished exams only)

2. **Environment Panel**
   - VNC connection
   - Terminal access
   - Connection status

### 2. Exam Flow Management

#### Initial Setup
1. **Session Validation**
   - Exam ID verification
   - Session state check
   - Environment preparation

2. **Interface Initialization**
   - Start or continue dialog
   - Timer configuration
   - Connection establishment

3. **State Restoration**
   - Previous session recovery
   - Time remaining calculation
   - Question state restoration

#### During Exam
1. **Timer Management**
   - Countdown tracking
   - Notices at 30, 10, 5 and 1 minutes
   - Scoring starts by itself when the time is up

2. **Question Navigation**
   - Next/Previous controls
   - Question selection
   - Flags, and the result of the last check

3. **Environment Control**
   - View switching
   - Panel resizing
   - Fullscreen management
   - Ctrl + Shift + Left or Right moves between the question and the environment

### 3. State Management

#### Exam State
- Start and end time, saved by the server as events
- Open question
- Flagged questions
- Results of the checks

#### UI State
- Panel sizes
- View selection
- Dialogs
- Loading states

### 4. API Integration

#### Endpoints
1. **Exam Status**
   - `/facilitator/api/v1/exams/{id}/status`
   - Asked every second until the environment is ready

2. **Exam Information**
   - `/facilitator/api/v1/exams/current`
   - Name, duration and start time of the exam

3. **Question Data**
   - `/facilitator/api/v1/exams/{id}/questions`
   - Loads all questions at once

4. **Question Check**
   - `POST /facilitator/api/v1/exams/{id}/questions/{questionId}/evaluate`
   - Scores a single question and returns the result of each check
   - Does not end the exam or change its final result

5. **Exam Events**
   - `POST /facilitator/api/v1/exams/{id}/events`
   - Saves when the exam was started and ended

6. **Exam End**
   - `POST /facilitator/api/v1/exams/{id}/evaluate` scores all questions
   - `POST /facilitator/api/v1/exams/{id}/terminate` deletes the session without a score

7. **Finished Exam**
   - `/facilitator/api/v1/exams/{id}/result`
   - `/facilitator/api/v1/exams/{id}/answers`

8. **Practice**
   - `/facilitator/api/v1/practice/questions` and `/facilitator/api/v1/practice/questions/{questionId}/solution`
   - `POST /facilitator/api/v1/practice/{id}/question` prepares another question on the same cluster

9. **Remote Desktop**
   - `/api/vnc-info`
   - `POST /facilitator/api/v1/remote-desktop/clipboard`

### 5. Error Handling

#### Connection Issues
- VNC connection failures
- Terminal disconnections
- API communication errors

#### State Recovery
- Session restoration
- Timer calculated from the saved start time
- Question state recovery

### 6. Security Features

#### Session Management
- Secure connections
- State validation
- Access control

#### Data Protection
- Secure communication
- State encryption
- Access restrictions

### 7. Performance Optimization

#### Resource Management
- Efficient rendering
- Connection pooling
- State caching

#### UI Responsiveness
- Smooth transitions
- Non-blocking operations
- Efficient updates

### 8. Browser Compatibility

#### Cross-browser Support
- Modern browser features
- Fallback mechanisms
- Consistent rendering

#### Mobile Support
- Responsive design
- Touch controls
- Adaptive layout

### 9. User Experience

#### Interface Feedback
- Loading states
- Progress indicators
- Status messages

#### Navigation
- Intuitive controls
- Clear indicators
- Easy access

### 10. Maintenance and Updates

#### Code Organization
- Modular structure
- Clear separation
- Maintainable components

#### Future Enhancements
- Feature addition points
- Integration capabilities
- Scalability options

## Component Interactions

### 1. Initial Page Load Sequence
```mermaid
sequenceDiagram
    participant User
    participant Browser
    participant UI
    participant API
    participant Environment

    User->>Browser: Access exam.html?id={id}
    Browser->>UI: load()
    UI->>UI: showLoader()
    loop Until the environment is prepared
        UI->>API: checkExamStatus(examId)
        API-->>UI: Status
    end
    UI->>API: fetchCurrentExamInfo() and fetchExamData(examId)
    API-->>UI: Exam information and questions
    alt Finished exam
        UI->>UI: openFinished()
    else Practice question
        UI->>UI: openPractice()
    else Full exam
        UI->>UI: openExam()
    end
    UI->>UI: hideLoader()
    UI->>Environment: openEnvironment(), for an exam after the dialog
    UI-->>User: Display exam interface
```

### 2. Exam Start Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant API
    participant Environment
    participant Timer

    Note over UI: The home page already created the session
    UI->>User: ask(describeStart())
    User->>UI: Click "Start exam"
    UI->>API: trackExamEvent(examStartTime)
    UI->>UI: Enter fullscreen mode
    UI->>Environment: openEnvironment()
    Environment-->>UI: Connection established
    UI->>Timer: startClock()
    Timer-->>UI: Timer running
    UI-->>User: Exam interface ready
```

### 3. Question Navigation Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant State

    Note over UI: All questions are already loaded
    User->>UI: Navigate to question
    UI->>UI: showQuestion(id)
    UI->>UI: renderFlag(), renderResult(), renderList()
    UI->>State: saveState()
    UI-->>User: Display new question
```

### 4. Environment Control Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant VNC
    participant Terminal
    participant State

    User->>UI: Switch view mode
    UI->>UI: showView(name)
    UI->>State: Save view preference
    alt Desktop
        UI->>VNC: connectDesktop(), only the first time
        VNC-->>UI: Desktop loaded
    else Terminal
        UI->>Terminal: openTerminal(), only the first time
        Terminal-->>UI: Terminal connected
    end
    Note over VNC,Terminal: The hidden one stays connected
    UI-->>User: View switched
```

### 5. Panel Resizing Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant State

    User->>UI: Start dragging divider
    UI->>UI: setPointerCapture()
    loop While dragging
        User->>UI: Pointer move
        UI->>UI: show(percent)
    end
    User->>UI: Release pointer
    UI->>State: save()
    UI-->>User: Panels resized
```

### 6. Error Recovery Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant Environment

    Note over UI: Connection error detected
    UI-->>User: showConnectionStatus(message, 'error')
    loop Until it works
        UI->>Environment: Connect again
    end
    Environment-->>UI: Connection restored
    UI-->>User: showConnectionStatus(message, 'success')
```

### 7. Exam End Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant API
    participant Timer

    User->>UI: Click "End exam"
    UI->>User: confirmEnd()
    User->>UI: Confirm end
    UI->>UI: finishExam()
    UI->>Timer: stopTimer()
    UI->>API: trackExamEvent(examEndTime)
    UI->>API: evaluateExam(examId)
    API-->>UI: Scoring started
    UI-->>User: Open /results?id={id}
    Note over UI,API: The environment stays until the session is deleted
```

### 8. State Management Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant State
    participant localStorage

    Note over UI: Question, flag or check result changed
    UI->>State: saveState()
    State->>localStorage: setItem('ckb_exam_state')
    Note over UI: Page reload
    UI->>State: loadState(session)
    State->>localStorage: getItem('ckb_exam_state')
    localStorage-->>State: State data
    State-->>UI: State, empty for another session
    UI-->>User: State restored
```

### 9. Timer Management Flow
```mermaid
sequenceDiagram
    participant UI
    participant Timer

    UI->>Timer: getRemainingMs(info)
    Timer-->>UI: Start time + duration - now
    UI->>Timer: startTimer()
    loop Every half second
        Timer->>UI: Update the time
        alt No time left
            Timer->>UI: onEnd(), finishExam(true)
        else 30, 10, 5 or 1 minutes left
            Timer->>UI: onNotice(), showToast()
        end
    end
```

### 10. Environment Initialization Flow
```mermaid
sequenceDiagram
    participant User
    participant UI
    participant API
    participant VNC
    participant Terminal

    UI->>UI: openEnvironment()
    alt Desktop is the saved view
        UI->>API: getVncInfo()
        API-->>UI: Connection details
        UI->>VNC: Load the frame
        VNC-->>UI: Desktop loaded
    else Terminal is the saved view, or the screen is small
        UI->>Terminal: openTerminal()
        Terminal-->>UI: Terminal connected
    end
    UI-->>User: Environment ready
```

## API Integration

All requests are in `js/components/exam-api.js`.

### 1. Exam Session Management
```javascript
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

const checkExamStatus = async examId => (await request(`/exams/${examId}/status`)).status;
const fetchExamData = examId => request(`/exams/${examId}/questions`);
const fetchCurrentExamInfo = () => request('/exams/current');
```

### 2. Question Management
```javascript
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
```

### 3. Environment Control
```javascript
// Function to get VNC info
async function getVncInfo() {
    const response = await fetch('/api/vnc-info');
    if (!response.ok) throw new Error(`Status ${response.status}`);
    return response.json();
}
```

## Event Handlers

### 1. Dialog Management
```javascript
// ask() resolves to true for the action, and to false for cancel or Escape
$('resetQuestionBtn').addEventListener('click', async () => {
    const isSure = await ask({
        title: 'Start this question over?',
        text: 'The cluster is cleaned and the question is prepared again. Everything you did for it is lost.',
        action: 'Start over',
        danger: true
    });
    if (isSure) openPracticeQuestion(practice.id);
});
```

### 2. View Management
```javascript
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

// In the header on wide screens, or else in the menu
const fullscreenButtons = [$('fullscreenBtn'), $('fullscreenMenuBtn')];
fullscreenButtons.forEach(button => button.addEventListener('click', () => {
    if (UiUtils.isFullscreen()) UiUtils.exitFullscreen();
    else UiUtils.requestFullscreen(document.documentElement);
}));
```

## State Management

### 1. Exam State
The state is kept in this browser under `ckb_exam_state`, only for the last session. The time isn't part of it, because the server knows when the exam started.
```javascript
function saveState() {
    if (isReview) return;
    state.question = currentId;
    state.flagged = questions.filter(question => question.flagged).map(question => question.id);
    state.results = Object.fromEntries(questions
        .filter(question => question.checkResult)
        .map(({ id, checkResult: { score, possibleScore, verificationResults } }) => [id, { score, possibleScore, verificationResults }]));
    ExamState.saveState(state);
}

function loadState(session) {
    const empty = { session, question: null, flagged: [], results: {} };
    try {
        const saved = JSON.parse(localStorage.getItem(KEY));
        return saved?.session === session ? { ...empty, ...saved } : empty;
    } catch (error) {
        return empty;
    }
}
```

### 2. UI State
| Key in localStorage | Content |
|---|---|
| `ckb_exam_view` | `desktop` or `terminal`, whatever was used last |
| `examPanelWidth` | Width of the question panel in percent |
| `ckb_terminal_note` | Set once the note about the terminal was shown |

## Error Handling

### 1. Connection Error Handling
The desktop and the terminal show their status over their own panel and connect again by themselves. The desktop tries again every 5 seconds until it can be reached, see `connectToRemoteDesktop()`.
```javascript
/** Show the status of a connection over its panel. A success goes away by itself. */
function showConnectionStatus(element, message, type = 'info') {
    element.textContent = message;
    element.dataset.type = type;
    element.classList.add('show');
    clearTimeout(element.hideTimer);
    if (type === 'success') element.hideTimer = setTimeout(() => element.classList.remove('show'), STATUS_MS);
}

// The terminal connects again after 2 seconds
socket.on('disconnect', () => {
    showStatus('The terminal lost its connection. Connecting again...', 'error');
    terminal.writeln('\r\n\x1b[1;31mConnection lost.\x1b[0m Connecting again...\r\n');
    setTimeout(() => { if (!socket.connected) socket.connect(); }, RETRY_MS);
});
```

### 2. State Recovery
- **Page opened again**: `describeReturn()` says how much time is left, then the exam goes on with the saved state
- **Time ran out while the page was closed**: The user chooses between the score and going on without a clock
- **Session deleted, or another question opened in it**: `leave()` explains it and goes back to the home page or the question list
- **Server not reached while loading**: A dialog offers to try again
- **Check failed**: The message is shown below the question, and the last result stays in the question list
- **Scoring could not start**: The user can try again or go back to the exam

## Conclusion

The `exam.html` file provides a comprehensive exam interface for the CK-B Simulator, implementing robust features for exam delivery, environment management, and user interaction. The modular design ensures maintainability and extensibility while providing a secure and reliable exam experience.

Key aspects of the implementation include:
- Split-panel interface for questions and environment
- Real-time timer and progress tracking
- Dual interface support (VNC and Terminal)
- Comprehensive error handling and recovery
- Secure session management
- Responsive and adaptive design 