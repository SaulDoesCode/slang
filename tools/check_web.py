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

    def subscribe():
        conn = HTTPConnection("127.0.0.1", port, timeout=5)
        conn.request("GET", "/events")
        stream = conn.getresponse()
        assert stream.status == 200 and stream.getheader("Content-Type") == "text/event-stream"
        return conn, stream

    def snapshot(stream):
        line = stream.readline()
        assert line.startswith(b"data: ") and stream.readline() == b"\n", line
        return json.loads(line[6:])

    assert "EventSource" in ask("/board")
    a, first = subscribe()
    b, second = subscribe()
    assert snapshot(first) == snapshot(second) == {"left": 0, "right": 0}
    assert ask("/right", b"") == snapshot(first) == snapshot(second) == {"left": 0, "right": 1}
    first.close()
    a.close()
    for path, status in [("/invalid", 500), ("/badstate", 500), ("/reject", 409),
                         ("/overflow", 500), ("/exhaust", 500), ("/late", 504)]:
        ask(path, status=status)
        assert ask("/score") == {"left": 0, "right": 1}
    assert ask("/left", b"") == snapshot(second) == {"left": 1, "right": 1}
    with ThreadPoolExecutor(8) as workers:
        totals = list(workers.map(lambda _: ask("/left", b"")["left"], range(48)))
    assert sorted(totals) == list(range(2, 50))
    second.close()
    b.close()
    c, fresh = subscribe()
    assert snapshot(fresh) == ask("/score") == {"left": 49, "right": 1}
    fresh.close()
    c.close()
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
        for invalid in ("GET /bad json absent >", "GET {/} text home >", "broken appState@",
                        "POST /bad events >"):
            app.write_text(APP.read_text() + invalid + "\n")
            result = subprocess.run([WEB, app, "0"], capture_output=True, timeout=6)
            assert result.returncode and b"http://" not in result.stdout, result
        app.write_text(APP.read_text() + """
0 visits#
{visits; visits~ >_} countVisits$
{201 replyStatus@ created >_} create$
{'{"left":99}' appState@} change$
{change.. broken >_} invalidJson$
{broken appState@ ok >_} badState$
{change.. 409 replyStatus@ conflict >_} reject$
{{0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef} >_} block$
{change.. 9000 block &&&} overflow$
{n~ temp#} spin$
{change.. 1000000 spin &&&} exhaust$
{change.. 127.0.0.1:0 slow addr udp_bind slow 3300 result udp_recv ok >_} late$
GET /late text late >
GET /badstate text badState >
GET /reject text reject >
GET /overflow text overflow >
GET /exhaust text exhaust >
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
    print("HTTP limits, rollback, live subscriptions, reconnect, 48 state updates and 48 isolated greetings passed")


if __name__ == "__main__":
    main()
