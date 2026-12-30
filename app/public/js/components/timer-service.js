/**
 * Timer Service
 * Counts down to the moment the exam ends. It compares clock times instead of counting
 * seconds, because browsers slow down the timers of pages in the background.
 */

const WARNING_MINUTES = 5;

let interval = null;

/**
 * @param {Object} info - Exam information with examDurationInMinutes and events
 * @returns {number|null} Milliseconds left, null when the exam has no clock
 */
function getRemainingMs(info) {
    const minutes = Number(info?.examDurationInMinutes);
    if (!minutes || info.noTimeLimit || info.events?.examEndTime) return null;
    const startTime = Number(info.events?.examStartTime);
    if (!startTime) return minutes * 60000;
    return Math.max(0, startTime + minutes * 60000 - Date.now());
}

/** Format like the clock of a video: 1:59:03, or 9:03 in the last hour */
function formatTime(ms) {
    const seconds = Math.ceil(ms / 1000);
    const parts = [Math.floor(seconds / 60) % 60, seconds % 60].map(part => String(part).padStart(2, '0'));
    const hours = Math.floor(seconds / 3600);
    return hours > 0 ? `${hours}:${parts.join(':')}` : `${Number(parts[0])}:${parts[1]}`;
}

/** Say how long something takes, like "1 hour 20 minutes" */
function describeTime(ms) {
    const { count } = window.ckbUi;
    const minutes = Math.ceil(ms / 60000);
    const hours = Math.floor(minutes / 60);
    return [hours && count(hours, 'hour'), (minutes % 60 || !hours) && count(minutes % 60, 'minute')].filter(Boolean).join(' ');
}

/**
 * Start the clock
 * @param {HTMLElement} element - Shows the clock
 * @param {HTMLElement} textElement - Gets the time as text
 * @param {number} remainingMs
 * @param {Object} options
 * @param {Array<number>} options.notices - Minutes left at which onNotice is called
 * @param {Function} options.onNotice - Gets the minutes
 * @param {Function} options.onEnd
 */
function startTimer(element, textElement, remainingMs, { notices, onNotice, onEnd }) {
    stopTimer();
    const endsAt = Date.now() + remainingMs;
    // Not the ones that are already in the past
    let waiting = notices.filter(minutes => minutes * 60000 < remainingMs);
    element.hidden = false;
    
    function tick() {
        const left = Math.max(0, endsAt - Date.now());
        textElement.textContent = formatTime(left);
        element.classList.toggle('timer-warning', left < WARNING_MINUTES * 60000);
        if (left === 0) {
            stopTimer();
            onEnd();
            return;
        }
        const passed = waiting.filter(minutes => left <= minutes * 60000);
        if (passed.length > 0) {
            // After a break of the computer several can pass at once
            onNotice(Math.min(...passed));
            waiting = waiting.filter(minutes => !passed.includes(minutes));
        }
    }
    
    interval = setInterval(tick, 500);
    tick();
}

function stopTimer() {
    clearInterval(interval);
    interval = null;
}

export { getRemainingMs, formatTime, describeTime, startTimer, stopTimer };
