"""A small JSON API over the tool-loan store, for use on the local network.

Reads are open. Writes need the ``X-Loan-Token`` header, so that a web page on another
site cannot submit one through a member's browser.
"""

import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Any
from urllib.parse import parse_qs, urlparse

from store import LoanError, Store

STORE = Store(os.environ.get("LOANS_DB", "loans.db"))
TOKEN = os.environ.get("LOANS_TOKEN", "")
LABEL_DIR = os.environ.get("LOANS_LABEL_DIR", "labels")


class Handler(BaseHTTPRequestHandler):
    """Routes: /tools, /tools/<id>, /loans, /loans/<id>/return, /loans/<id>/transfer, /labels/<file>."""

    def reply(self, status: int, body: Any) -> None:
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def body(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length", 0))
        return json.loads(self.rfile.read(length) or b"{}")

    def allowed(self) -> bool:
        if self.headers.get("Content-Type", "").startswith("application/json"):
            return self.headers.get("X-Loan-Token") == TOKEN
        return True

    def do_GET(self) -> None:
        url = urlparse(self.path)
        query = parse_qs(url.query)
        if url.path == "/tools":
            sort = query.get("sort", ["name"])[0]
            page = int(query.get("page", ["1"])[0])
            self.reply(200, STORE.list_tools(sort=sort, page=page))
        elif url.path.startswith("/labels/"):
            with open(os.path.join(LABEL_DIR, url.path[len("/labels/"):]), "rb") as handle:
                data = handle.read()
            self.send_response(200)
            self.send_header("Content-Type", "image/png")
            self.end_headers()
            self.wfile.write(data)
        else:
            self.reply(404, {"error": "not found"})

    def do_POST(self) -> None:
        if not self.allowed():
            self.reply(403, {"error": "missing or wrong token"})
            return
        try:
            body = self.body()
            parts = urlparse(self.path).path.strip("/").split("/")
            if parts == ["tools"]:
                self.reply(201, {"id": STORE.add_tool(**body)})
            elif len(parts) == 2 and parts[0] == "tools":
                STORE.update_tool(int(parts[1]), body)
                self.reply(200, {"ok": True})
            elif parts == ["loans"]:
                self.reply(201, {"id": STORE.lend(**body)})
            elif len(parts) == 3 and parts[2] == "return":
                STORE.give_back(int(parts[1]))
                self.reply(200, {"ok": True})
            elif len(parts) == 3 and parts[2] == "transfer":
                self.reply(201, {"id": STORE.transfer(int(parts[1]), body["member"])})
            else:
                self.reply(404, {"error": "not found"})
        except LoanError as exc:
            self.reply(400, {"error": str(exc)})


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8099), Handler).serve_forever()
