const { Client } = require('ssh2');

class SSHTerminal {
    constructor(config) {
        this.config = {
            host: config.host || 'remote-terminal',
            port: config.port || 22,
            username: config.username || 'candidate',
            password: config.password || 'password',
            readyTimeout: 30000,
            keepaliveInterval: 10000
        };
    }

    handleConnection(socket) {
        console.log('New SSH terminal connection established');
        
        const ssh = new Client();
        const terminal = { stream: null, size: {}, isClosed: false };
        
        // The browser sends its size right after connecting, before the shell is there
        socket.on('resize', (dimensions) => {
            const { cols, rows } = dimensions || {};
            if (![cols, rows].every(number => Number.isInteger(number) && number > 0)) return;
            terminal.size = { cols, rows };
            if (terminal.stream) terminal.stream.setWindow(rows, cols, 0, 0);
        });
        
        // It can also leave before the shell is there
        socket.on('disconnect', () => {
            console.log('Client disconnected from SSH terminal');
            terminal.isClosed = true;
            if (terminal.stream) terminal.stream.close();
            ssh.end();
        });
        
        ssh.on('ready', () => {
            console.log('SSH connection established');
            if (terminal.isClosed) {
                ssh.end();
                return;
            }
            this.createShellSession(ssh, socket, terminal);
        });
        
        ssh.on('error', (err) => {
            console.error('SSH connection error:', err);
            socket.emit('data', `SSH connection error: ${err.message}\r\n`);
            socket.disconnect();
        });
        
        ssh.connect(this.config);
    }

    createShellSession(ssh, socket, terminal) {
        const { size } = terminal;
        ssh.shell(size, (err, stream) => {
            if (err) {
                console.error('SSH shell error:', err);
                socket.emit('data', `Error: ${err.message}\r\n`);
                socket.disconnect();
                return;
            }
            
            terminal.stream = stream;
            // The size can have changed while the shell was starting
            if (terminal.size !== size) stream.setWindow(terminal.size.rows, terminal.size.cols, 0, 0);
            this.setupStreamHandlers(stream, socket, ssh);
        });
    }

    setupStreamHandlers(stream, socket, ssh) {
        stream.on('data', (data) => {
            socket.emit('data', data.toString('utf-8'));
        });
        
        stream.on('close', () => {
            console.log('SSH stream closed');
            ssh.end();
            socket.disconnect();
        });
        
        stream.on('error', (err) => {
            console.error('SSH stream error:', err);
            socket.emit('data', `Error: ${err.message}\r\n`);
        });
        
        socket.on('data', (data) => {
            if (typeof data === 'string') stream.write(data);
        });
    }
}

module.exports = SSHTerminal; 