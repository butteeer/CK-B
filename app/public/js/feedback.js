/**
 * The feedback form at the bottom of the results page
 */
(function() {
    const $ = id => document.getElementById(id);
    
    $('testimonialConsent').addEventListener('change', event => {
        $('testimonialFields').hidden = !event.currentTarget.checked;
    });
    
    $('feedbackForm').addEventListener('submit', async event => {
        event.preventDefault();
        const rating = Number(new FormData(event.currentTarget).get('rating'));
        const isTestimonial = $('testimonialConsent').checked;
        const name = $('testimonialName').value.trim();
        $('ratingError').textContent = rating ? '' : 'Choose a number of stars.';
        $('nameError').textContent = isTestimonial && !name ? 'Enter your name, or don\'t allow the quote.' : '';
        if (!rating) {
            document.querySelector('.star-rating input').focus();
            return;
        }
        if (isTestimonial && !name) {
            $('testimonialName').focus();
            return;
        }
        
        $('submitFeedbackBtn').disabled = true;
        $('feedbackDone').textContent = '';
        const examId = new URLSearchParams(window.location.search).get('id');
        try {
            const response = await fetch(`/facilitator/api/v1/exams/metrics/${examId}`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({
                    type: 'feedback',
                    rating,
                    comment: $('feedbackComment').value.trim(),
                    isTestimonial,
                    name: isTestimonial ? name : '',
                    socialHandle: isTestimonial ? $('testimonialSocial').value.trim() : ''
                })
            });
            if (!response.ok) throw new Error(`Status ${response.status}`);
            $('feedbackForm').hidden = true;
            $('feedbackDone').textContent = 'Thank you, your feedback was sent.';
        } catch (error) {
            console.error('Error sending the feedback:', error);
            $('feedbackDone').textContent = 'Your feedback could not be sent. Please try again.';
        }
        $('submitFeedbackBtn').disabled = false;
    });
})();
