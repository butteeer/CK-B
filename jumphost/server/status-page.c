/* A small web page for the practice questions: answers every request on port 443 with "status: ok" */
#include <arpa/inet.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

int main(void) {
    const char *answer = "HTTP/1.0 200 OK\r\nContent-Length: 11\r\n\r\nstatus: ok\n";
    struct sockaddr_in address = {.sin_family = AF_INET, .sin_port = htons(443)};
    int on = 1, server = socket(AF_INET, SOCK_STREAM, 0);

    signal(SIGPIPE, SIG_IGN);
    setsockopt(server, SOL_SOCKET, SO_REUSEADDR, &on, sizeof on);
    if (bind(server, (struct sockaddr *)&address, sizeof address) || listen(server, 16)) {
        perror("status-page: port 443");
        return 1;
    }
    for (;;) {
        char request[2048];
        int client = accept(server, NULL, NULL);
        if (client < 0) continue;
        struct timeval limit = {.tv_sec = 2};
        setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &limit, sizeof limit);
        if (read(client, request, sizeof request) > 0) write(client, answer, strlen(answer));
        close(client);
    }
}
