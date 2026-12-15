{The route table runs once. Handlers on a line share request-local bindings.} //
{args 0 request [l]} readRequest$
{{Slang is listening.} >_} home$
{request~ /params/name name json_text
 name~ quoted json_quote
 '{}' /hello quoted~ answer json_set
 answer~ >_} greet$
{400 replyStatus@ '{"error":"expected JSON"}' >_} badJson$
{value~ >_} validJson$
{request~ /body body json_text
 body~ {} value json_get
 validJson.? // badJson.! //} echoJson$
{request~ >_} inspectRequest$
GET {/} text home >
GET {/hello/{name}} json readRequest greet >
GET /request json readRequest inspectRequest >
POST /echo json readRequest echoJson >

{An in-memory scoreboard shared by every tab. Only the public score lives here.} //
'{"left":0,"right":0}' appState@
{appState~ >_} score$
{{/left} side`} leftPoint$
{{/right} side`} rightPoint$
{appState~ side~ points json_get
 points~ 1 + =~ next#
 appState~ side~ next~ updated json_set
 updated~ appState@
 score..} addPoint$
GET /score json score >
POST /left json leftPoint addPoint >
POST /right json rightPoint addPoint >
GET /events events >

{'<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Echo Court · Live scores</title>
<style>
body{margin:0;background:#0b1026;color:#fff;font:16px system-ui;display:grid;place-items:center;min-height:100svh}
main{width:min(90vw,600px)}h1{font-style:italic;letter-spacing:-.05em}
section{display:flex;gap:12px}button{flex:1;min-width:0;background:#151d39;color:#82ffdd;border:1px solid currentColor;border-radius:18px;padding:24px 0;font:bold 18px system-ui;cursor:pointer}
button+button{color:#ff966c}b{display:block;font:700 clamp(40px,12vw,88px) monospace}small{color:#c2cce2}
</style><main><small id="status">Connecting…</small><h1>Echo Court</h1>
<section><button data-side="left"><b id="left">–</b>Left +1</button>
<button data-side="right"><b id="right">–</b>Right +1</button></section>
<p>Open this page in another tab to follow the score live.</p></main>
<script>
const el = id => document.getElementById(id)
const stream = new EventSource("/events")
stream.onmessage = event => {
  const score = JSON.parse(event.data)
  el("left").textContent = score.left
  el("right").textContent = score.right
  el("status").textContent = "● Live scores"
}
stream.onerror = () => { el("status").textContent = "Reconnecting…" }
for (const button of document.querySelectorAll("button")) {
  button.onclick = async () => {
    const res = await fetch("/" + button.dataset.side, {method: "POST"}).catch(() => null)
    if (!res?.ok) el("status").textContent = "Score update failed"
  }
}
</script></html>' >_} board$
GET /board html board >
