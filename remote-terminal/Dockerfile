# Use a minimal Alpine Linux base image
FROM alpine:latest

# Install OpenSSH server
RUN apk add --no-cache openssh openrc

# Create candidate user and set password
RUN adduser -D candidate && echo "candidate:password" | chpasswd

# Configure SSH for password authentication
RUN echo "PasswordAuthentication yes" >> /etc/ssh/sshd_config
RUN echo "StrictHostKeyChecking no" >> /etc/ssh/ssh_config
RUN echo "UserKnownHostsFile=/dev/null" >> /etc/ssh/ssh_config
# The virtual machines can only be reached through the terminal machine of the exam
RUN printf 'Host cp1 worker1 worker2\n  User candidate\n  ProxyCommand ssh -q -W %%h:%%p candidate@ckad9999\n  LogLevel ERROR\n' >> /etc/ssh/ssh_config

# Copy the MOTD file
COPY motd /etc/motd

# Cleans up between exams
COPY reset-terminal.sh /usr/local/bin/reset-terminal
RUN chmod 755 /usr/local/bin/reset-terminal

# Generate SSH host keys (necessary for SSH to work)
RUN ssh-keygen -A

# Expose SSH port
EXPOSE 22

# Start SSH daemon when the container runs
CMD ["/usr/sbin/sshd", "-D"]
