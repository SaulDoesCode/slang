{Read a player name and persist a nested save as one transaction.} //
player <_
player~ namejson json_quote
{{"player":{"hp":404},"items":[],"map":null}} /player/name namejson~ game json_set
game~ /items/- {"orb"} saved json_set
game.s3db saves status db_open
saves status db_begin
saves slot1 saved~ status db_put
saves current slot1 status db_put
saves status db_commit
saves status db_close
game.s3db saves status db_open
saves current slot db_get
saves slot~ state db_get
state~ /player/name who json_text  who~ >
state~ /items/0 item json_text  item~ >
saves keysout db_keys  keysout~ >
saves status db_close
