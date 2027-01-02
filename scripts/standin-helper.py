#!/usr/bin/env python3
"""Starts stand-ins for the UI tests, because a test in the simulator can't start a Mac program.

Test equipment, never part of the app. It listens on 127.0.0.1 only and runs nothing but the kit's stand-in.
POST /start {"args": [...]}            -> {"id": 1, "code": "avgen-remote:..."}, or 404 when it doesn't start in 50 seconds
POST /type  {"id": 1, "text": "allow"}
POST /wait  {"id": 1, "start": "ASK "} -> {"line": "..."}, or 404 when it doesn't come in 15 seconds
POST /look  {"id": 1}                 -> {"text": "..."}: what it is doing, and what the computer is busy with
POST /stop  {"id": 1}
"""
import json
import queue
import signal
import subprocess
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PROGRAM = Path(__file__).resolve().parent.parent / "build/standin/debug/standin"
running = {}


class StandIn:
    def __init__(self, args):
        self.process = subprocess.Popen([PROGRAM, *args], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        self.lines = queue.Queue()
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for line in self.process.stdout:
            self.lines.put(line.rstrip("\n"))

    def type(self, text):
        self.process.stdin.write(text + "\n")
        self.process.stdin.flush()

    def look(self):
        def ask(*command):
            try:
                return subprocess.run(command, capture_output=True, text=True, timeout=40).stdout
            except (OSError, subprocess.TimeoutExpired) as error:
                return f"{command[0]}: {error}\n"
        busiest = "\n".join(ask("ps", "-Aro", "pid,pcpu,stat,etime,comm").splitlines()[:16])
        return f"ended: {self.process.poll()}\nunread: {list(self.lines.queue)}\n{busiest}\n{ask('sample', str(self.process.pid), '2', '-mayDie')}"

    def wait(self, start, seconds=15):
        end = time.monotonic() + seconds
        while (left := end - time.monotonic()) > 0:
            try:
                line = self.lines.get(timeout=left)
            except queue.Empty:
                break
            if line.startswith(start):
                return line
        return None


class Handler(BaseHTTPRequestHandler):
    def do_POST(self):
        asked = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))) or "{}")
        answer = {}
        if self.path == "/start":
            one = StandIn([str(a) for a in asked.get("args", [])])
            running[one.process.pid] = one
            line = one.wait("CODE ", 50)  # GitHub's machines are slow at times
            answer = None if line is None else {"id": one.process.pid, "code": line[5:]}
        elif (one := running.get(asked.get("id"))) is None:
            answer = None
        elif self.path == "/type":
            one.type(asked["text"])
        elif self.path == "/wait":
            line = one.wait(asked["start"])
            answer = None if line is None else {"line": line}
        elif self.path == "/look":
            answer = {"text": one.look()}
        elif self.path == "/stop":
            running.pop(asked["id"]).process.terminate()
        else:
            answer = None
        data = json.dumps(answer or {}).encode()
        self.send_response(404 if answer is None else 200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *_):
        pass


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, lambda *_: sys.exit())  # so that "finally" runs
    server = ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), Handler)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        for one in running.values():
            one.process.terminate()
