#!/bin/bash

# Log startup
echo "Starting CKAD VNC service at $(date)"

# Run in the background - don't block the main container startup
python3 /tmp/agent.py &

exit 0 