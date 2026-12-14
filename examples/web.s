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
