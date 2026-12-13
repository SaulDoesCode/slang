{{"z":null,"units":[{"hp":404,"name":"","loot":[]}],"a/b":{"~":"λ"}}} doc@
doc~ /units/0/hp val json_get  yes? no! val~ >
doc~ /z val json_get  yes? no! val~ >
doc~ /unknown val json_get  yes? no! val~ >
doc~ /units/0/name val json_text  yes? no! {<~val~>} >
doc~ '/a~1b/~0' val json_text  val~ >
doc~ {} keysout json_keys  keysout~ >
doc~ /units/0/loot/- {"orb"} updated json_set
updated~ /units/0/loot val json_get  val~ >
updated~ /units/0/loot val json_type  val~ >
{a "b"} quoted json_quote  quoted~ >
{[01]} {} val json_get  yes? no! val~ >
{星} raw to_hex  raw~ decoded from_hex  raw~ decoded~ >
