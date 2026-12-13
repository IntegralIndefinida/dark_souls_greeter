#!/usr/bin/env python3
"""Fake greetd: speaks the greetd IPC protocol on a socket so the greeter runs in a window. Password is "password"."""
import json
import os
import socket
import struct
import sys


def send(conn, msg):
    data = json.dumps(msg).encode()
    conn.sendall(struct.pack("=I", len(data)) + data)


def recv(conn):
    head = conn.recv(4, socket.MSG_WAITALL)
    if len(head) < 4:
        return None
    (n,) = struct.unpack("=I", head)
    return json.loads(conn.recv(n, socket.MSG_WAITALL))


path = sys.argv[1]
if os.path.exists(path):
    os.unlink(path)
srv = socket.socket(socket.AF_UNIX)
srv.bind(path)
srv.listen(1)

while True:
    conn, _ = srv.accept()
    while (req := recv(conn)) is not None:
        shown = {k: "***" if k == "response" else v for k, v in req.items()}
        print("fakegreetd <-", shown, file=sys.stderr, flush=True)
        if req["type"] == "start_session":  # what real greetd hands to /bin/sh -c (it joins cmd with spaces)
            print("fakegreetd would run: exec " + " ".join(req["cmd"]), file=sys.stderr, flush=True)
        if req["type"] == "create_session":
            send(conn, {"type": "auth_message", "auth_message_type": "secret", "auth_message": "Password:"})
        elif req["type"] == "post_auth_message_response" and req.get("response") != "password":
            send(conn, {"type": "error", "error_type": "auth_error", "description": "Authentication failed"})
        else:
            send(conn, {"type": "success"})
