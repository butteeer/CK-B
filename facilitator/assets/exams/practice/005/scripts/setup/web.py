#!/usr/bin/python3
"""web.py NAME PORT: answers with its name and the address of the client. /large is 1 MB."""
import http.server
import socket
import sys

name, port = sys.argv[1], int(sys.argv[2])


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        client = self.client_address[0].replace("::ffff:", "")
        body = b"x" * 1_000_000 if self.path == "/large" else f"{name} port={port} client={client}\n".encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    address_family = socket.AF_INET6  # Also takes IPv4


Server(("::", port), Handler).serve_forever()
