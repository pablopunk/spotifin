import http.server, base64, os, sys
ROOT = os.path.dirname(os.path.abspath(__file__))
class H(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **k): super().__init__(*a, directory=ROOT, **k)
    def do_POST(self):
        name = os.path.basename(self.path.strip('/'))
        data = self.rfile.read(int(self.headers['Content-Length']))
        png = base64.b64decode(data.split(b',', 1)[1])
        open(os.path.join(ROOT, 'out', name), 'wb').write(png)
        self.send_response(200); self.end_headers(); self.wfile.write(b'ok')
http.server.ThreadingHTTPServer(('127.0.0.1', 8193), H).serve_forever()
