"""Loopback-only forwarding proxy for the SDK probe. No arbitrary destinations or tunnels."""
import argparse
import base64
import hmac
import http.client
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit


class ProxyHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if (url.scheme, url.netloc, url.path, url.query) != ("http", "hihttp-probe.invalid", "/license", ""):
            return self.send_error(403)
        if not hmac.compare_digest(self.headers.get("Proxy-Authorization", ""), self.server.expected):
            self.send_response(407)
            self.send_header("Proxy-Authenticate", 'Basic realm="HiHttp loopback"')
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        upstream = http.client.HTTPConnection("127.0.0.1", self.server.origin_port, timeout=5)
        try:
            # Proxy credentials never leave the proxy hop.
            upstream.request("GET", "/license")
            response = upstream.getresponse()
            data = response.read()
            self.send_response(response.status)
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)
        finally:
            upstream.close()


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("port", type=int)
    parser.add_argument("origin_port", type=int)
    parser.add_argument("password_file", help="local probe-specific password, not a user account")
    args = parser.parse_args()
    with open(args.password_file, "rb") as stream:
        password = stream.read().strip()
    if not password:
        parser.error("empty probe password")
    with ThreadingHTTPServer(("127.0.0.1", args.port), ProxyHandler) as server:
        server.origin_port = args.origin_port
        server.expected = "Basic " + base64.b64encode(b"probe:" + password).decode("ascii")
        server.serve_forever()
