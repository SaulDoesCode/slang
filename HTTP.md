# Slang HTTP applications

Build the server with the same locked dependencies as Studio. Run the [sample application](examples/web.s) on loopback.

```sh
cargo build --release --locked -p s3-server --bin s3-web
target/release/s3-web examples/web.s 8080
```

Open [the greeting](http://127.0.0.1:8080/hello/Saul) or send a JSON document from another terminal.

```sh
curl -H 'Content-Type: application/json' -d '{"score":17}' http://127.0.0.1:8080/echo
```

The port defaults to 8080. Pass 0 to let the OS choose a port. The server prints its URL after binding. Stop it with Ctrl+C.

## Routes and handlers

An app is an ordinary Slang program. Run it with `s3 run` to inspect its route table. Each nonempty output line lists a method, a Salvo path, a response format and one or more script names. Put the scripts in execution order. Wrap paths containing braces or the division word `/` in braces.

```text
{args 0 request [l]} readRequest$
{request~ /params/name name json_text
 name~ quoted json_quote
 '{}' /hello quoted~ answer json_set
 answer~ >_} greet$
GET {/hello/{name}} json readRequest greet >
```

For `GET /hello/Saul`, Salvo selects the route and the interpreter runs `readRequest..` followed by `greet..`. The response is `{"hello":"Saul"}`. Handler names use ASCII letters, digits and underscores. Supported methods are GET, POST, PUT, PATCH and DELETE. Use `text`, `html` or `json`. The server checks JSON output before sending it.

- Argument zero is a JSON object with `method`, `path`, `params`, `query` and `body`. Each query key maps to an array in arrival order. The body is UTF-8 text. Parse it explicitly for JSON requests.
- Write the body with `>_`. Set a status with `201 replyStatus@`. The default is 200. A status assignment alone continues the handler chain.
- Startup defines the initial bindings. Handlers in one chain share their changes. The next request starts from the initial values. Files, open sockets and workers stay with the machine that created them.
- The host parses the app and each chain at startup. Request data enters through arguments. Keep it as data and use `json_quote` or `json_set` to construct JSON.

## Shared state and live scores

Run the example, then open [the scoreboard](http://127.0.0.1:8080/board) in two tabs. Each button posts a point. Both tabs follow the updated score using the browser's EventSource API. This standalone demo counts manual points. Echo Court gameplay remains independent.

```text
'{"points":0}' appState@
{appState~ >_} score$
{appState~ /points total json_get
 total~ 1 + =~ next#
 appState~ /points next~ updated json_set
 updated~ appState@
 score..} point$
GET /score json score >
POST /point json point >
GET /events events >
```

Initialize `appState@` with valid JSON at startup to opt into a single in-memory snapshot, limited to 64 KiB. Each request starts with the latest committed value in `appState~`. The interpreter handles one job at a time, so simultaneous increments see successive values. All other bindings remain request-local. Restarting the process restores the startup value.

A changed snapshot commits only after a 2xx result, successful validation of the response and state, and acceptance by the HTTP task. A timeout that closes the reply channel discards pending changes. Acceptance happens before network delivery. An interrupted client may need to read the current score before retrying. File writes and other external effects have their own lifetimes.

The optional `GET /events events >` route publishes **the entire snapshot**. Keep private data out of published state. It takes no handler. Each subscription gets the current compact JSON immediately and receives updates when it changes. Reconnection starts at the latest snapshot. Slow readers can skip intermediate values. A keepalive comment follows 15 seconds of inactivity. Streaming runs outside the interpreter with a three-second timeout per send.

```sh
curl -N http://127.0.0.1:8080/events
# From a second terminal, using examples/web.s
curl -X POST http://127.0.0.1:8080/left
```

## Execution limits

The [Rust host](server/src/bin/s3-web.rs) uses Studio's Salvo and Tokio dependencies. HTTP tasks submit work to one interpreter thread with a 64-job queue. A full queue returns 503. Each body has a 64 KiB limit and a three-second read timeout. The response wait has a separate three-second timeout. Requests that expire in the queue get skipped. Each chain has a 100,000-operation budget. The interpreter checks cancellation and output overflow every 1,000 operations. The output buffer retains at most 1 MiB plus one byte for overflow detection.

Use trusted local applications. Slang retains host access. A timeout cannot interrupt a running blocking host call, and that call can delay later requests. Streaming currently covers server-sent state snapshots. General response streams, interruption of blocking calls and public deployment remain open.

Run `python3 -B tools/check_web.py` after building to check real HTTP requests, startup errors, request isolation, repeated query parameters, JSON responses, live subscriptions, reconnects, failed updates and concurrent clients.
