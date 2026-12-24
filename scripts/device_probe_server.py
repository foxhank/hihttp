"""Run from the SDK root: py -I scripts/device_probe_server.py LICENSE"""
import argparse
import gzip
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

PORT = 18765
LIMIT = 256 * 1024


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, data=b"", location=None, retry_after=None):
        self.send_response(code)
        if retry_after is not None:
            self.send_header("Retry-After", retry_after)
        if location:
            self.send_header("Location", location)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def read_body(self):
        if self.headers.get("Transfer-Encoding", "").lower() == "chunked":
            data = bytearray()
            while True:
                line = self.rfile.readline(128)
                size = int(line.split(b";")[0].strip(), 16)
                if size < 0 or len(data) + size > LIMIT:
                    raise ValueError("invalid chunk size")
                if size == 0:
                    if self.rfile.readline(1024) != b"\r\n":
                        raise ValueError("unexpected trailer")
                    return bytes(data)
                data.extend(self.rfile.read(size))
                if self.rfile.read(2) != b"\r\n":
                    raise ValueError("invalid chunk")
        size = int(self.headers.get("Content-Length", 0))
        if not 0 <= size <= LIMIT:
            raise ValueError("invalid content length")
        return self.rfile.read(size)

    def dispatch(self):
        try:
            data = self.read_body()
            encoding = self.headers.get("Content-Encoding", "").lower()
            if self.path == "/license" and self.command == "GET":
                return self.reply(200, self.server.payload)
            if self.path in ("/408", "/503", "/503-delay"):
                if self.command != "PUT" or data != self.server.payload:
                    return self.reply(422)
                if self.path == "/408":
                    return self.reply(408)
                return self.reply(503, retry_after="0" if self.path == "/503" else "1")
            if self.command == "PUT" and self.path in ("/300", "/301", "/307") and data == self.server.payload:
                return self.reply(int(self.path[1:]), location="end" + self.path)
            if self.path in ("/end/300", "/end/301"):
                ok = self.command == "GET" and not data
            elif self.path == "/end/307":
                ok = self.command == "PUT" and data == self.server.payload
            elif self.path == "/query":
                ok = self.command == "QUERY" and data == self.server.payload
            elif self.path == "/gzip":
                import io
                with gzip.GzipFile(fileobj=io.BytesIO(data)) as stream:
                    ok = (self.command == "POST" and encoding == "gzip"
                          and stream.read(len(self.server.payload) + 1) == self.server.payload)
            else:
                return self.reply(404)
            self.reply(200 if ok else 422)
        except (EOFError, OSError, ValueError):
            self.reply(400)

    do_GET = do_PUT = do_POST = do_QUERY = dispatch


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("file", type=Path)
    args = parser.parse_args()
    payload = args.file.read_bytes()
    if not 0 < len(payload) < LIMIT // 2:
        parser.error("pass the repository LICENSE as the payload")
    with ThreadingHTTPServer(("127.0.0.1", PORT), Handler) as server:
        server.payload = payload
        server.serve_forever()
