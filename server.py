"""Test pages for the iOS simulator. /a/ is a bare page, /b/ has strict headers, a manifest and a service worker.
Usage: python3 server.py <port> <log file>"""
import json, os, socket, socketserver, subprocess, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE, LOG = Path(__file__).parent / "stranica", Path(sys.argv[2])
APP_HEADERS = {
    "Content-Security-Policy": "default-src 'none'; object-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self'; connect-src 'self'; worker-src 'self' blob:; child-src 'self' blob:; manifest-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
    "X-Content-Type-Options": "nosniff", "Referrer-Policy": "no-referrer", "Cross-Origin-Opener-Policy": "same-origin",
    "Permissions-Policy": "camera=(), microphone=(), payment=(), usb=()", "Cache-Control": "no-cache",
}
PROGRAMS = ("com.apple.webapp", "com.apple.SafariViewService", "com.apple.mobilesafari")
MANIFEST = {"name": "ProbaB", "short_name": "ProbaB", "start_url": "./", "scope": "./", "display": "standalone", "icons": []}
SW = "self.addEventListener('install',()=>self.skipWaiting());self.addEventListener('activate',e=>e.waitUntil(clients.claim()));self.addEventListener('fetch',e=>{if(e.request.method==='GET')e.respondWith(fetch(e.request))});"


class Handler(BaseHTTPRequestHandler):
    def reply(self, body, kind, code=200):
        body = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        for k, v in (APP_HEADERS if self.path.startswith("/b/") else {"Cache-Control": "no-cache"}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        p = self.path.split("?")[0]
        if p in ("/a/", "/b/"):
            b = p == "/b/"
            head = '<link rel="manifest" href="manifest.webmanifest">' if b else '<meta name="apple-mobile-web-app-capable" content="yes">'
            html = (HERE / "index.html").read_text("utf-8").replace("{{NAME}}", "ProbaB" if b else "ProbaA").replace("{{HEAD}}", head)
            return self.reply(html, "text/html; charset=utf-8")
        if p in ("/a/page.js", "/b/page.js"):
            return self.reply((HERE / "page.js").read_text("utf-8"), "text/javascript; charset=utf-8")
        if p == "/b/manifest.webmanifest":
            return self.reply(json.dumps(MANIFEST), "application/manifest+json")
        if p == "/b/sw.js":
            return self.reply(SW, "text/javascript; charset=utf-8")
        part = p.split("/")
        if len(part) == 4 and part[1] == "mac" and part[2] in ("revoke", "reset") and part[3] in PROGRAMS:  # the iPhone's permission for one program
            r = subprocess.run(["xcrun", "simctl", "privacy", os.environ["ID"], part[2], "location", part[3]], capture_output=True, text=True, timeout=50)
            return self.reply(f"exit {r.returncode} {(r.stdout + r.stderr).strip()[:200]}", "text/plain")
        self.reply("no", "text/plain", 404)

    def do_POST(self):
        body = self.rfile.read(min(int(self.headers.get("Content-Length") or 0), 10000)).decode("utf-8", "replace")
        with LOG.open("a", encoding="utf-8") as f:
            f.write(time.strftime("%H:%M:%S ") + body + "\n")
        self.reply("", "text/plain")

    def log_message(self, form, *a):
        print(time.strftime("%H:%M:%S"), form % a, flush=True)


class Server(ThreadingHTTPServer):
    address_family = socket.AF_INET6

    def server_bind(self):
        self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)  # localhost is ::1 and 127.0.0.1
        socketserver.TCPServer.server_bind(self)  # HTTPServer also looks up the computer's name, which can take half a minute on a Mac


Server(("::", int(sys.argv[1])), Handler).serve_forever()
