// What each word does, for completion, hover and the palette.
use crate::json::J;
use std::sync::OnceLock;

/// (group, word, signature, description)
pub const CMDDOC: &[(&str, &str, &str, &str)] = &[
    ("io", ">", "values… >", "Write a newline, then each value preceded by one space."),
    ("io", ">_", "values… >_", "Write each value with no separators and no newline."),
    ("io", "<_", "[dest] <_", "Read one stdin line into mem[dest] (default _). mem[eof] = 1 at end of input."),
    ("io", "<", "cmd <", "Run a shell command; mem[r] = stdout, numbers[rc] = exit code."),
    ("file", "w", "path text w", "Write a file."),
    ("file", "+w", "path text +w", "Append to a file, creating it."),
    ("file", "mv", "from to mv", "Move a file, overwriting."),
    ("file", "r", "path [dest] r", "mem[dest] = file contents; dest defaults to the path."),
    ("file", "r@", "path off len dest r@", "mem[dest] = up to len bytes from byte off."),
    ("file", "f", "path name mode [err] f", "Open a handle. Modes r w a r+ w+ a+. With err given, a failure sets mem[err] and runs err."),
    ("file", "+f", "name off key [err] +f", "Write mem[key] at byte off."),
    ("file", "@f", "name off len dest @f", "mem[dest] = up to len bytes at off; eof flag when fewer were read."),
    ("file", "f_", "name text [err] f_", "Write text and a newline at the current position."),
    ("file", "_f", "name dest _f", "mem[dest] = next line; eof flag when no line was read."),
    ("file", "?eof", "name ?eof", "mem[eof] = 1 when the handle is at end (or missing), else 0."),
    ("file", "f-", "name f-", "Close a handle."),
    ("file", "tcp", "addr name mode [err] tcp", "Network handle. Mode c connects to host:port, s listens (numbers[port] = the port), a accepts on the listener named addr (mem[peer] = the other side). Use cn or an to enable TCP_NODELAY on connect or accept."),
    ("json", "json_quote", "text dest json_quote", "Quote text as a JSON string. ow marks success. On failure dest holds the reason."),
    ("json", "json_get", "doc path dest json_get", "Read a JSON value by pointer, keeping quotes on strings. ow marks success. On failure dest holds the reason."),
    ("json", "json_text", "doc path dest json_text", "Read a JSON string as plain text. ow marks success. On failure dest holds the reason."),
    ("json", "json_type", "doc path dest json_type", "Return the JSON type at a pointer. ow marks success. On failure dest holds the reason."),
    ("json", "json_keys", "doc path dest json_keys", "Sorted keys of an object as a JSON array. ow marks success. On failure dest holds the reason."),
    ("json", "json_set", "doc path value dest json_set", "Return updated JSON. Use /- to append to an array. ow marks success. On failure dest holds the reason."),
    ("bytes", "byte_power", "hex power dest byte_power", "Expand each byte to its full little-endian power, 1 through 8."),
    ("bytes", "byte_square", "hex dest byte_square", "Expand each byte to its little-endian 16-bit square."),
    ("bytes", "byte_batch", "path prefix width plan dest byte_batch", "Copy and patch blocks under a prefix guard. Sync before the last block."),
    ("bytes", "byte_hist", "hex dest byte_hist", "Ascending byte and count pairs, omitting zero counts."),
    ("bytes", "byte_len", "hex dest byte_len", "Length in bytes. ow marks success."),
    ("bytes", "byte_uint", "hex dest byte_uint", "Read one to four unsigned little-endian bytes. ow marks success."),
    ("inflate", "byte_inflate", "hex dest byte_inflate", "Decode raw DEFLATE bytes."),
    ("inflate", "byte_gunzip", "hex dest byte_gunzip", "Decode and verify gzip members."),
    ("archive", "byte_archive", "hex dest byte_archive", "Inspect and verify ZIP, tar or compressed tar."),
    ("archive", "byte_member", "hex name dest byte_member", "Read a verified archive member as bytes."),
    ("paths", "path_clean", "path dest path_clean", "Normalize a slash path lexically."),
    ("paths", "path_join", "base path dest path_join", "Resolve a slash path against a base."),
    ("paths", "path_relative", "base path dest path_relative", "Make a path relative to a base."),
    ("paths", "path_parent", "path dest path_parent", "Return the parent path."),
    ("paths", "path_base", "path dest path_base", "Return the last component."),
    ("paths", "path_ext", "path dest path_ext", "Return the extension without its dot."),
    ("paths", "path_stem", "path dest path_stem", "Return the file stem."),
    ("paths", "path_match", "path glob dest path_match", "Match a path against a glob and return 1 or 0."),
    ("archive", "fs_archive", "path budget dest fs_archive", "Verify an archive and list entries within the byte budget."),
    ("archive", "fs_member", "path name budget dest fs_member", "Read a verified member within the byte budget."),
    ("archive", "fs_gunzip", "path budget dest fs_gunzip", "Read gzip members within the byte budget."),
    ("paths", "fs_walk", "root glob dest fs_walk", "List matching relative files in sorted JSON order."),
    ("bytes", "byte_deflate", "hex dest byte_deflate", "Compress bytes as a raw DEFLATE stream."),
    ("bytes", "byte_crc", "hex dest byte_crc", "Compute IEEE CRC-32. ow marks success."),
    ("bytes", "byte_cmp", "a b dest byte_cmp", "Compare byte strings in unsigned lexical order. ow marks success."),
    ("bytes", "byte_view", "hex mode dest byte_view", "XOR each byte with mode modulo 256. Modes 256 through 511 also reverse byte order."),
    ("bytes", "byte_xfind", "haystack needle dest byte_xfind", "First byte offset matching under any constant XOR mask, or -1."),
    ("bytes", "byte_find_many_rows", "values first end patterns offsets byte_find_many_rows", "First byte offsets in row order then pattern order, -1 for misses. Supply 1 to 64 hex patterns."),
    ("bytes", "byte_xfind_many_rows", "values first end patterns offsets byte_xfind_many_rows", "As byte_find_many_rows with a constant XOR mask per occurrence."),
    ("bytes", "byte_xfind_rows", "values first end needle offsets byte_xfind_rows", "First byte offset matching one constant XOR mask per match, or -1 per row. Invalid input preserves offsets."),
    ("bytes", "byte_find_rows", "values first end needle offsets byte_find_rows", "First byte offset or -1 per value in [first,end). Invalid hex or range clears ow and preserves the output list."),
    ("bytes", "byte_find", "haystack needle dest byte_find", "First byte offset of a binary substring or -1. ow marks valid input."),
    ("bytes", "byte_common", "a b dest byte_common", "Count leading equal bytes. ow marks success."),
    ("bytes", "byte_le", "integer width dest byte_le", "Encode a checked little-endian unsigned integer in one to four bytes. ow marks success."),
    ("bytes", "byte_pad", "hex length dest byte_pad", "Zero-pad to a byte length. ow marks success."),
    ("bytes", "byte_slice", "hex offset length dest byte_slice", "Extract an exact byte range. ow marks success."),
    ("bytes", "byte_read", "path offset length dest byte_read", "Read an exact binary range, or the rest when length is zero. ow marks success."),
    ("bytes", "byte_patch", "path expected hex width last dest byte_patch", "Write changed blocks, syncing before the final block. Returns block count. Requires equal lengths and caller recovery."),
    ("bytes", "byte_append", "path expected suffix dest byte_append", "Compare the full file, append binary bytes under the publication lock, sync and return the new length."),
    ("bytes", "byte_publish", "path expected hex dest byte_publish", "Publish if the current bytes match. Use - to create exclusively. ow marks success."),
    ("json", "to_hex", "text dest to_hex", "Encode UTF-8 bytes as lowercase hex. ow marks success. On failure dest holds the reason."),
    ("json", "from_hex", "hex dest from_hex", "Decode hex to UTF-8 text. ow marks success. On failure dest holds the reason."),
    ("tcp", "tcp_listen", "addr listener dest tcp_listen", "Listen on an IP socket address and return the local address. Check ow for success."),
    ("tcp", "tcp_connect", "addr stream ms dest tcp_connect", "Connect to an IP socket address and return the peer address. Check ow for success."),
    ("tcp", "tcp_accept", "listener stream ms dest tcp_accept", "Wait for one connection and return the peer address. Check ow for success."),
    ("tcp", "tcp_send", "stream text ms dest tcp_send", "Send one framed UTF-8 message and return its byte length. Check ow for success."),
    ("tcp", "tcp_recv", "stream maxBytes ms dest tcp_recv", "Read one framed UTF-8 message within the byte limit and deadline. Check ow for success."),
    ("tcp", "tcp_close", "endpoint dest tcp_close", "Close a framed listener or stream. Check ow for success."),
    ("udp", "udp_bind", "addr socket dest udp_bind", "Bind a UDP socket. Return its local address. ow marks success. On failure dest holds the reason."),
    ("udp", "udp_send", "socket addr hex dest udp_send", "Send one datagram. Return the byte count. ow marks success. On failure dest holds the reason."),
    ("udp", "udp_recv", "socket ms dest udp_recv", "Receive one packet as JSON with peer, len and hex. Timeout in ms. ow marks success. On failure dest holds the reason."),
    ("udp", "udp_close", "socket dest udp_close", "Release a UDP socket. ow marks success. On failure dest holds the reason."),
    ("db", "db_open", "path store dest db_open", "Open or create a versioned .s3db snapshot. ow marks success. On failure dest holds the reason."),
    ("db", "db_get", "store key dest db_get", "Read a text value. A missing key clears ow. ow marks success. On failure dest holds the reason."),
    ("db", "db_put", "store key value dest db_put", "Write a text value. ow marks success. On failure dest holds the reason."),
    ("db", "db_del", "store key dest db_del", "Delete a key. ow marks success. On failure dest holds the reason."),
    ("db", "db_keys", "store dest db_keys", "Read sorted keys as a JSON array. ow marks success. On failure dest holds the reason."),
    ("db", "db_begin", "store dest db_begin", "Start a transaction. ow marks success. On failure dest holds the reason."),
    ("db", "db_commit", "store dest db_commit", "Publish all pending changes together. ow marks success. On failure dest holds the reason."),
    ("db", "db_rollback", "store dest db_rollback", "Discard pending changes. ow marks success. On failure dest holds the reason."),
    ("db", "db_close", "store dest db_close", "Close the handle, discarding any open transaction. ow marks success. On failure dest holds the reason."),
    ("pixel", "#px", "w h #px", "The canvas is w × h pixels (each 1..65535; 256 × 256 before any pixel word). The pixels that fit stay; the rest are colour 1 1 1."),
    ("pixel", "px*", "r g b px*", "Every pixel of the canvas is the colour. A colour value is 1..256, 1 the darkest; its whole part counts, held to 1..256."),
    ("pixel", "px", "x y r g b px", "The pixel at x y (0-based, from the top left) is the colour. A pixel off the canvas is not written."),
    ("pixel", "px[]", "x y w h r g b px[]", "Every pixel of the w × h rectangle at x y that lies on the canvas is the colour."),
    ("pixel", "@px", "x y r g b @px", "numbers[r], numbers[g], numbers[b] = the colour at x y, for the three names given; 1 1 1 off the canvas."),
    ("pixel", "px=", "rs gs bs px=", "The canvas from three lists of colour values, row after row from the top left; a pixel past the end of a list keeps its value in that channel."),
    ("pixel", "px>", "[hz] px>", "Shows the canvas as a frame in the live view and waits for the next of hz steps a second (60; 0 does not wait). Sets tick, sec, mx my mb (the pointer and its buttons on the picture), key (pressed since the last frame) and keys (held); ow is set while a viewer is on. With no viewer it shows nothing and clears ow, so a loop `… px> step.?` runs once."),
    ("pixel", ">px", "path >px", "Write the canvas to a file: BMP when the path ends in .bmp, else PNG."),
    ("num", "+", "a b [dest] +", "numbers[dest] = a + b (dest defaults to =)."),
    ("num", "-", "a b [dest] -", "numbers[dest] = a − b."),
    ("num", "*", "a b [dest] *", "numbers[dest] = a × b."),
    ("num", "/", "a b [dest] /", "numbers[dest] = a ÷ b."),
    ("num", "^", "a b [dest] ^", "numbers[dest] = a to the power b."),
    ("num", "%", "a b [dest] %", "numbers[dest] = Euclidean remainder of a by b."),
    ("num", "n", "value name n", "numbers[name] = value."),
    ("num", "#prng", "[seed [seed2 [dest]]] #prng", "With a seed, reseed; numbers[dest] (default rn) = next float in [0, 1)."),
    ("num", "`prng", "[seed [seed2 [dest]]] `prng", "As #prng; mem[dest] = 32 letters from a-zA-Z."),
    ("cond", "=", "a b =", "ow = same text."),
    ("cond", "!=", "a b !=", "ow = different text."),
    ("cond", "&", "a b &", "ow = ow and same text."),
    ("cond", ";", "a b ;", "ow = ow and different text."),
    ("cond", "==", "a b ==", "ow = equal as numbers."),
    ("cond", "<<", "a b <<", "ow = a < b."),
    ("cond", ">>", "a b >>", "ow = a > b."),
    ("cond", "<<=", "a b <<=", "ow = a ≤ b."),
    ("cond", ">>=", "a b >>=", "ow = a ≥ b."),
    ("cond", "!!", "!!", "ow = not ow."),
    ("list", "l", "values… list l", "Append each value to the list, in order."),
    ("list", "-l", "list -l", "mem[$] = removed last item, 404 when empty."),
    ("list", "lcopy", "source destination lcopy", "Replace a list with an independent snapshot of the source."),
    ("bytes", "byte_walk", "hex offset state labels bases targets fallback stops posDest stateDest byte_walk", "Consume bytes through sparse transition lists until a stop or end. Invalid input clears ow and preserves both destinations."),
    ("list", "[l]", "list i dest [l]", "mem[dest] = item i; negative i counts from the end."),
    ("list", "l=", "value list i l=", "Item i = value."),
    ("list", "l-", "list l-", "Delete the list."),
    ("list", "#l", "list [dest] #l", "numbers[dest] = length."),
    ("list", "@@", "prefix [i n] @@", "The values of the names prefix0, prefix1, … on the line, up to the first with no value; with i n, the n names from prefix{i}, 404 for one with no value. The length is where the values stop."),
    ("list", "@=", "values… prefix @=", "prefix0, prefix1, … = the values, in order."),
    ("list", "/l", "text list [sep] /l", "Split text into list: on whitespace, into characters with {} as sep, or on sep."),
    ("list", "l/", "list dest [sep] l/", "mem[dest] = items joined with sep (default space)."),
    ("list", "#s", "text [dest] #s", "numbers[dest] = number of characters."),
    ("code", "?)", "table key [default] ?)", "table holds pairs k v; the v for key (or default) runs as code and leaves its stack."),
    ("code", "&&&", "count name &&&", "Call name count times; numbers[n] = 0 … count−1."),
    ("code", "><", "value word ><", "From now on the word runs value as code wherever it stands. A body sees definitions older than itself."),
    ("code", "//", "notes… //", "Clear the stack: a comment stands to the left of //."),
    ("code", "<-", "<-", "End the current script or unit; the stack is kept as its result."),
    ("code", "<--", "[code] <--", "End the program with an exit code."),
    ("kern", "(", "… k (", "Keep the top k values; the rest of the line waits in a frame."),
    ("kern", ")", ")", "Put the waiting values back underneath the current ones."),
    ("kern", "~", "… code ~", "Run the top value as code on the rest of the line."),
    ("kern", "##", "… ##", "Push how many values are on the line."),
    ("thread", "t", "path… t", "Start a worker per file; numbers[threads] = last index."),
    ("thread", "<t", "code i <t", "Send code to worker i; it runs it and returns mem[out] if set."),
    ("thread", "t_read", "i wait dest t_read", "Receive worker text as data. Zero polls, one waits. On failure ow clears and dest holds a diagnostic."),
    ("thread", ">t", "i >t", "Take worker i's next result and run it here."),
    ("thread", "-t", "i -t", "Stop worker i."),
    ("thread", "***", "path… ***", "Run each file in a fresh interpreter, then run each one's mem[out] here, in order."),
];

/// (word, signature, description) for the words a graph runtime adds.
pub const HOSTDOC: &[(&str, &str, &str)] = &[
    ("move", "dx dy dz move", "Move the running sphere, then refresh strikes."),
    ("aim", "x y z aim", "Set the running sphere's aim, then refresh strikes."),
    ("at", "name at", "Aim at the named sphere's center."),
    ("pos", "pos", "Push the running sphere's x y z."),
    ("hit", "hit", "Push the name of the sphere the ray strikes, or 404."),
    ("reach", "n reach", "Set the reach of the running sphere's ray."),
    ("emit", "emit", "Send the line along out now; the line stays."),
    ("self", "self", "Push the running sphere's name."),
    ("spawn", "name spawn", "Start a zone now, taking its captures."),
    ("join", "name join", "Wait until the zone is quiet, end it, release its captures."),
    ("give", "name give", "In a gate body: move the name into the crossing."),
    ("zone", "zone", "Push the current zone's name."),
    ("host", "host", "Push the current zone's host:port, or local."),
    ("inbox", "inbox", "Push the number of waiting messages."),
    ("schema", "name schema", "Push the names of the datum's transform parts that differ from standard."),
];

pub const CAPDOC: &[(&str, &str, &str)] = &[
    ("~", "look", "Look up the name and run its value as a word."),
    ("`", "set", "mem[name] = the line."),
    ("#", "num", "numbers[name] = first value."),
    (";", "inc", "numbers[name] += first value or 1."),
    (":", "dec", "numbers[name] −= first value or 1."),
    ("$", "def", "Define script name from the line."),
    (".", "call", "Call script name (one value on the line = repeat count)."),
    ("..", "pass", "Call script name once on the current line."),
    ("@", "pop", "Move the top value into mem[name]."),
];

pub struct LibWord {
    pub word: String,
    pub file: &'static str,
    pub doc: String,
}

/// Every public word the standard library defines, with its doc comment.
pub fn lib_words() -> &'static [LibWord] {
    static W: OnceLock<Vec<LibWord>> = OnceLock::new();
    W.get_or_init(|| {
        let mut out: Vec<LibWord> = Vec::new();
        for &(file, src) in crate::LIB {
            for line in src.lines() {
                let Some(p) = line.find("' ><") else { continue };
                let Some(q) = line[..p].rfind('\'') else { continue };
                let word = &line[q + 1..p];
                if word.starts_with('_') || word.is_empty() {
                    continue;
                }
                let rest = line[p + 4..].trim();
                let doc = rest.strip_prefix('{').and_then(|r| r.rfind("} //").map(|i| r[..i].to_string())).unwrap_or_default();
                if !out.iter().any(|w| w.word == word && w.file == file) {
                    out.push(LibWord { word: word.to_string(), file, doc });
                }
            }
        }
        out
    })
}

const MODES: &[&str] = &["std/sh.s"];

/// A word the general library (not a mode) defines.
pub fn lib_doc(w: &str) -> Option<&'static LibWord> {
    lib_words().iter().find(|x| x.word == w && !MODES.contains(&x.file))
}

pub fn cmd_doc(w: &str) -> Option<&'static (&'static str, &'static str, &'static str, &'static str)> {
    CMDDOC.iter().find(|c| c.1 == w)
}

/// The palette: commands by group, library words by file, graph words, caps.
pub fn palette() -> J {
    let mut groups: Vec<(String, Vec<J>)> = Vec::new();
    let mut add = |g: &str, item: J| match groups.iter_mut().find(|x| x.0 == g) {
        Some(x) => x.1.push(item),
        None => groups.push((g.to_string(), vec![item])),
    };
    for (g, w, sig, d) in CMDDOC {
        add(g, J::obj().with("w", (*w).into()).with("kind", "cmd".into()).with("sig", (*sig).into()).with("doc", (*d).into()));
    }
    for (w, sig, d) in HOSTDOC {
        add("graph", J::obj().with("w", (*w).into()).with("kind", "geo".into()).with("sig", (*sig).into()).with("doc", (*d).into()));
    }
    for lw in lib_words() {
        add(lw.file, J::obj().with("w", lw.word.clone().into()).with("kind", "lib".into()).with("doc", lw.doc.clone().into()));
    }
    let caps = J::Arr(CAPDOC.iter().map(|(s, n, d)| J::obj().with("sigil", (*s).into()).with("name", (*n).into()).with("doc", (*d).into())).collect());
    J::obj()
        .with("groups", J::Arr(groups.into_iter().map(|(g, v)| J::obj().with("name", g.into()).with("items", J::Arr(v))).collect()))
        .with("caps", caps)
}
