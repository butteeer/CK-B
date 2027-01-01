const fs = require('fs');
const path = require('path');

class RouteService {
    constructor(publicService, vncService) {
        this.publicService = publicService;
        this.vncService = vncService;
    }

    // Serve a page with the site's own address in its link preview tags
    sendPage(req, res, name) {
        const protocol = req.get('x-forwarded-proto') || req.protocol;
        const origin = `${protocol}://${req.get('host')}`.replace(/[^\w.:\/\[\]-]/g, '');
        const file = path.join(this.publicService.getPublicDir(), name);
        res.type('html').send(fs.readFileSync(file, 'utf8').replace(/{{origin}}/g, () => origin));
    }

    // Must be registered before the static files, which include the raw pages
    setupPageRoutes(app) {
        app.get(['/', '/index.html'], (req, res) => this.sendPage(req, res, 'index.html'));
        app.get(['/practice', '/practice.html'], (req, res) => this.sendPage(req, res, 'practice.html'));
        app.get(['/signup', '/login'], (req, res) => this.sendPage(req, res, 'account.html'));
        app.get('/profile', (req, res) => this.sendPage(req, res, 'profile.html'));
        app.get(['/history', '/history.html'], (req, res) => this.sendPage(req, res, 'history.html'));
    }

    setupRoutes(app) {
        // API endpoint to get VNC server info
        app.get('/api/vnc-info', (req, res) => {
            res.json(this.vncService.getVNCInfo());
        });

        // Health check endpoint
        app.get('/health', (req, res) => {
            res.status(200).json({ status: 'ok', message: 'Service is healthy' });
        });

        // Catch-all route to serve index.html for any other requests
        app.get('*', (req, res) => {
            // Special handling for exam page
            if (req.path === '/exam') {
                res.sendFile(path.join(this.publicService.getPublicDir(), 'exam.html'));
            } 
            // Special handling for results page
            else if (req.path === '/results') {
                res.sendFile(path.join(this.publicService.getPublicDir(), 'results.html'));
            }
            else {
                this.sendPage(req, res, 'index.html');
            }
        });

        // Handle errors
        app.use((err, req, res, next) => {
            console.error('Server error:', err);
            res.status(500).sendFile(path.join(this.publicService.getPublicDir(), '50x.html'));
        });
    }
}

module.exports = RouteService; 