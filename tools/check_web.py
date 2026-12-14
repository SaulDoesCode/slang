"""Exercise s3-web over real HTTP on an ephemeral loopback port."""
import json
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from http.client import HTTPConnection
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parents[1]
WEB = ROOT / "target/release/s3-web"
APP = ROOT / "examples/web.s"


def check(port):
    def ask(path, body=None, status=200, method=None):
        conn = HTTPConnection("127.0.0.1", port, timeout=5)
        try:
            conn.request(method or ("GET" if body is None else "POST"), path, body)
            res = conn.getresponse()
            raw = res.read()
            assert res.status == status, (path, res.status, raw[:100])
            if res.getheader("Content-Type") == "application/json":
                return json.loads(raw)
            return raw.decode()
        finally:
            conn.close()

    assert ask("/") == "Slang is listening."
    assert ask("/hello/Saul") == {"hello": "Saul"}
    assert ask("/request?x=1&x=2&tag=a+b") == {
        "method": "GET", "path": "/request", "params": {},
        "query": {"x": ["1", "2"], "tag": ["a b"]}, "body": "",
    }
    obj = {"symbols": ["λ", "}", "~name~", "one\ntwo"], "ok": True}
    assert ask("/echo", json.dumps(obj, ensure_ascii=False).encode()) == obj
    assert ask("/echo", b"?", 400) == {"error": "expected JSON"}
    assert ask("/echo", b"false") is False
    ask("/echo", b"\xff", 400)
    ask("/echo", b"a" * 65537, 413)
    ask("/missing", status=404)
    ask("/invalid", status=500)
    assert ask("/status", method="PUT", status=201) == "created"
    assert ask("/count") == "1"
    assert ask("/count") == "1"
    with ThreadPoolExecutor(8) as workers:
        replies = list(workers.map(lambda i: ask(f"/hello/name{i}"), range(48)))
    assert replies == [{"hello": f"name{i}"} for i in range(48)]


def main():
    with tempfile.TemporaryDirectory() as d:
        app = Path(d) / "test.s"
        for invalid in ("GET /bad json absent >", "GET {/} text home >"):
            app.write_text(APP.read_text() + invalid + "\n")
            result = subprocess.run([WEB, app, "0"], capture_output=True, timeout=6)
            assert result.returncode and b"http://" not in result.stdout, result
        app.write_text(APP.read_text() + """
0 visits#
{visits; visits~ >_} countVisits$
{201 replyStatus@ created >_} create$
{broken >_} invalidJson$
GET /count text countVisits >
GET /invalid json invalidJson >
PUT /status text create >
""")
        with subprocess.Popen([WEB, app, "0"], stdout=subprocess.PIPE, text=True) as server:
            try:
                url = urlsplit(server.stdout.readline().strip())
                assert url.hostname == "127.0.0.1" and url.port
                check(url.port)
            finally:
                server.terminate()
                server.wait(timeout=5)
    print("HTTP routes, payload limits, request isolation and 48 concurrent-client requests passed")


if __name__ == "__main__":
    main()
