# Dummy fortune server for testing.
# serves `./traits_example.json`
import time
from os import path
from http.server import BaseHTTPRequestHandler, HTTPServer

RESPONSE_DELAY_SECONDS = 15

class DelayedHandler(BaseHTTPRequestHandler):
	def _log_request(self):
		global dummy_contents
		print(f"\n--- {self.command} {self.path} ---")
		print("Headers:")
		print(self.headers)

		content_length = int(self.headers.get("Content-Length", 0))
		if content_length > 0:
			body = self.rfile.read(content_length).decode(errors="replace")
			print("Body:")
			print(body)
		print("-" * 30)

		time.sleep(RESPONSE_DELAY_SECONDS)
		self.send_response(200)
		self.end_headers()
		self.wfile.write(dummy_contents)

	def do_GET(self): self._log_request()
	def do_POST(self): self._log_request()
	def do_PUT(self): self._log_request()
	def do_DELETE(self): self._log_request()

if __name__ == "__main__":
	dummy_contents: bytes
	with open(path.join(path.curdir, "traits_example.json")) as file:
		dummy_contents = file.read().encode(errors="replace")
	server_address = ('0.0.0.0', 1251)
	httpd = HTTPServer(server_address, DelayedHandler)
	print(f"listening on {server_address[0]}:{server_address[1]}...")
	try:
		httpd.serve_forever()
	except KeyboardInterrupt:
		httpd.server_close()
		print("server closed")
