use s3_core::rt::{Out, Program, Rt, Status};
use std::sync::{Arc, Mutex};

fn run(src: &str) -> String {
    static P: Program = Program::with_lib(s3_core::LIB);
    let output = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&P, Out::Buf(output.clone()));
    if let Status::Error(e) = rt.run_text(src) {
        panic!("{e}")
    }
    rt.flush();
    let bytes = output.lock().unwrap().clone();
    String::from_utf8(bytes).unwrap()
}

#[test]
fn strict_json_and_pointer_edges() {
    let parse = s3_core::json::J::strict;
    for bad in [
        "01",
        "-01",
        ".2",
        "2.",
        "1e+",
        "+1",
        "1e999",
        "\"\t\"",
        r#""\uD800\u0061""#,
        r#""\uDE00""#,
    ] {
        assert!(parse(bad).is_err(), "{bad}");
    }
    assert_eq!(parse(r#""\uD83D\uDE00""#).unwrap().str(), Some("😀"));
    assert_eq!(parse("-1.2E+2").unwrap().num(), Some(-120.));
    assert_eq!(run(r#"
        '{"x":1,"x":2,"a":3}' {} v json_get  v~ >
        '[0]' /01 v json_get  v~ >!
        '[0]' /9 v json_get  v~ >!
        '{}' '/~9' v json_get  v~ >!
        '{}' /a/b 4 v json_set  v~ >!
        '[0]' /0 false v json_set  v~ >?
        'null' {} '[1]' v json_set  v~ >?
    "#), "\n {\"a\":3,\"x\":2}\n invalid index\n missing\n invalid pointer\n missing\n [false]\n [1]");
}

#[test]
fn packet_boundaries_and_errors() {
    let payload = "00ff0123".repeat(2048);
    let src = r#"
        127.0.0.1:0 sock addr udp_bind
        sock addr~ {PAYLOAD} count udp_send count~ >
        sock 1000 pkt udp_recv
        pkt~ /hex answer json_text answer~ >
        sock addr~ 0 status udp_send status~ >!
        sock 0 status udp_recv status~ >!
        sock status udp_close
        sock 50 status udp_recv status~ >!
        ff status from_hex status~ >!
    "#
    .replace("PAYLOAD", &payload);
    assert_eq!(run(&src), format!("\n 8192\n {payload}\n invalid hex\n expected positive timeout in ms\n unknown socket\n invalid UTF-8"));
}

#[test]
fn transactions_conflicts_and_format_guard() {
    let dir = std::env::temp_dir().join(format!(
        "s3-test-data-{}-{}",
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos()
    ));
    std::fs::create_dir(&dir).unwrap();
    let path = dir.join("test.s3db");
    let execute = |s: &str| run(&s.replace("PATH", &path.to_string_lossy()));
    assert_eq!(
        execute(
            r#"
        'PATH' one ok db_open
        'PATH' two ok db_open
        one ok db_begin
        one empty {} ok db_put
        one literal {404} ok db_put
        one literal got db_get  got~ >?
        one ok db_rollback
        one literal got db_get  got~ >!
        one ok db_begin
        one empty {} ok db_put
        one literal {404} ok db_put
        one ok db_commit
        two stale bad msg db_put  msg~ >!
        one ok db_begin
        one literal ok db_del
        one ok db_close
    "#
        ),
        "\n 404\n missing\n store changed"
    );
    assert_eq!(
        execute(
            r#"
        'PATH' db ok db_open
        db literal got db_get  yes? no! got~ >
        db empty got db_get  yes? no! {<~got~>} >
        db empty ok db_del
        db keysout db_keys keysout~ >
    "#
        ),
        "\n yes 404\n yes <>\n [\"literal\"]"
    );
    let original = std::fs::read(&path).unwrap();
    std::fs::write(dir.join("test.s3db.pending"), "busy").unwrap();
    assert_eq!(
        execute("'PATH' db ok db_open db x y msg db_put msg~ >!"),
        "\n store busy"
    );
    assert_eq!(std::fs::read(&path).unwrap(), original);
    std::fs::write(&path, "other-format").unwrap();
    assert_eq!(
        execute("'PATH' db msg db_open msg~ >!"),
        "\n unknown store format"
    );
    assert_eq!(std::fs::read(&path).unwrap(), b"other-format");
    std::fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn low_latency_tcp_preserves_peer_and_error_scripts() {
    let src = r#"
        127.0.0.1:0 server s tcp
        {127.0.0.1:~port~} client cn tcp
        server conn an tcp
        {~peer~} {} != {peer present} >?
        client ping f_ conn request _f request~ >
        conn pong f_ client reply _f reply~ >
        conn f- client f- server f-
        server gone an {{closed listener} >} tcp
    "#;
    assert_eq!(run(src), "\n peer present\n ping\n pong\n closed listener");
}

#[test]
fn byte_words_and_canonical_record_lengths() {
    assert_eq!(
        run("std/bytes.s. {123456789} asbytes crc32 > 65535 le16 65536 le16 > 128 var14 16383 var14 > ff7f unvar14 8000 unvar14 80 unvar14 ffff unvar14 >"),
        "\n 3421780262\n ffff integer does not fit\n 8001 ff7f\n 16383 varint-error varint-error varint-error"
    );
}

#[test]
fn slang_leaf_matches_recovered_v11_encoder() {
    // Recovered store/page.rs LEAF2 with three inline entries, including
    // CRC, shared prefix, directory, value tags and all trailing zeroes.
    let page = format!("{:0<8192}", "55fb09e90a000000000000000000000003030061622f0c0014001b0001610a66697273740162086e657874017a086c617374");
    assert_eq!(
        run(
            "std/flats.s. {ab/z} last flatput {ab/a} first flatput {ab/b} next flatput flatpage >_"
        ),
        page
    );
    assert_eq!(
        run(&format!(
            "std/flats.s. {{{page}}} flatload {{ab/}} flatkeys > {{ab/b}} flatget >"
        )),
        "\n ab/a ab/b ab/z\n next"
    );
    let damaged = format!("00{}", &page[2..]);
    assert_eq!(run(&format!("std/flats.s. x kept flatput {{{damaged}}} flatload flaterror > ff flatload flaterror > x flatget >")), "\n bad-crc\n invalid-leaf\n kept");
    // Reseal malformed first slot so the decoder must validate the directory.
    let payload = format!("{}0d{}", &page[8..44], &page[46..]);
    assert_eq!(
        run(&format!(
            "std/flats.s. {{{payload}}} crc32 le32 c@ {{~c~{payload}}} flatload flaterror >"
        )),
        "\n invalid-leaf"
    );
}

#[test]
fn slang_leaf_binary_keys_and_rollback() {
    assert_eq!(
        run(include_str!("../../examples/flats.s")),
        "\n loot/coin loot/ring\n gold\n 3\n bell tower"
    );
    assert_eq!(run("std/flats.s. FF 00ff flatputb 0001 {} flatputb flatcommit ff flatdelb flatrollback {} flatkeysb > ff flatgetb > {} flatkeys flaterror > 0001 flatgetb {present} {absent} if > aa flatgetb {present} {absent} if >"),
        "\n 0001 ff\n 00ff\n invalid-utf8\n  present\n  absent");
    assert_eq!(run("std/flats.s. a b flatput flatcommit {} 1000 padbytes val@ {n~ le8 {~val~} flatputb} put$ 5 put &&& flatcommit flaterror flatcount > flatrollback flatcount >"), "\n page-full 6\n 1");
}

#[test]
fn slang_leaf_disk_commit_rejects_lost_updates() {
    let dir = std::env::temp_dir().join(format!("s3-leaf-{}", std::process::id()));
    std::fs::create_dir(&dir).unwrap();
    let path = dir.join("test.leaf");
    let file = path.display();
    let result = run(&format!("std/flats.s. k old flatput {{{file}}} flatcreate {{{file}}} flatcreate flaterror > k new flatput flatcommit flatnew {{{file}}} flatopen k flatget > flatpage prev@ {{{file}}} {{~prev~}} deadbeef publishbytes drop k local flatput flatcommit flaterror > k flatget > flatrollback k flatget >"));
    let bytes = std::fs::read(&path).unwrap();
    std::fs::remove_file(&path).unwrap();
    std::fs::remove_dir(dir).unwrap();
    assert_eq!(result, "\n file exists\n new\n file changed\n local\n new");
    assert_eq!(bytes, [0xde, 0xad, 0xbe, 0xef]);
}

#[test]
fn byte_ranges_and_publication_lock() {
    let path = std::env::temp_dir().join(format!("s3-binary-{}", std::process::id()));
    let file = path.display();
    let lock = format!("{file}.pending");
    std::fs::write(&path, [0, 0xfe, 0xff]).unwrap();
    std::fs::write(&lock, b"other writer").unwrap();
    let result = run(&format!("std/bytes.s. {{{file}}} 1 2 readbytes > {{{file}}} 1 3 readbytes > {{{file}}} 00feff 42 publishbytes drop {{changed}} {{busy}} if > AABB aAb0 commonbytes FF ff byteorder >"));
    let bytes = std::fs::read(&path).unwrap();
    let pending = std::fs::read(&lock).unwrap();
    std::fs::remove_file(&path).unwrap();
    std::fs::remove_file(&lock).unwrap();
    assert_eq!(result, "\n feff\n invalid read length\n busy\n 1 0");
    assert_eq!(bytes, [0, 0xfe, 0xff]);
    assert_eq!(pending, b"other writer");
}

#[test]
fn slang_tree_cursor_and_snapshot() {
    assert_eq!(
        run(include_str!("../../examples/flatsdb.s")),
        "\n 1 12\n 8200\n loot/coin gold\n loot/ring silver"
    );
    assert_eq!(
        run("std/flatsdb.s. flatdbnew {} 950 padbytes val@
        {n~ le8 {~val~} flatputb} put$ 9 put &&& flatdbcommit
        flatdbimage saved@ flatnew {~saved~} flatdbload
        03 06 flatrangeb flatnextb bytelen > flatnextb bytelen > flatnextb bytelen >
        flatnextb flaterror > 03 06 flatrangeb 04 flatdelb flatnextb flaterror >
        flatdbrollback 04 flatgetb bytelen >"),
        "\n 03 950\n 04 950\n 05 950\n   end\n   cursor-invalid\n 950"
    );
}

#[test]
fn slang_tree_reopens_and_recovers_a_complete_generation() {
    let path = std::env::temp_dir().join(format!("s3-tree-{}", std::process::id()));
    let file = path.display();
    assert_eq!(
        run(&format!(
            "std/flatsdb.s. flatdbnew {{}} 950 padbytes val@
        {{n~ le8 {{~val~}} flatputb}} put$ 9 put &&&
        {{big}} asbytes {{}} 8200 padbytes flatputb z hello flatput
        {{{file}}} flatdbcreate z changed flatput flatdbcommit flatdbtxn >"
        )),
        "\n 2"
    );
    let image = std::fs::read(&path).unwrap();
    let pages: Vec<_> = image.chunks_exact(4096).collect();
    assert_eq!(&pages[0][16..24], b"FLATSDB2");
    assert_eq!(&pages[0][24..32], &[11, 0, 0, 0, 0, 16, 0, 0]);
    assert_eq!(
        pages.iter().step_by(2).map(|p| p[4]).collect::<Vec<_>>(),
        [1, 4, 4, 4, 10, 10, 10, 11, 8]
    );
    let read = format!("std/flatsdb.s. {{{file}}} flatdbopen flatdbtxn flatcount z flatget > {{big}} asbytes flatgetb bytelen >");
    assert_eq!(run(&read), "\n 2 11 changed\n 8200");
    for page in [0, 2, 8, 14, 16] {
        let mut broken = image.clone();
        broken[page * 4096 + 100] ^= 1;
        std::fs::write(&path, &broken).unwrap();
        assert_eq!(run(&read), "\n 1 11 hello\n 8200", "page {page}");
    }
    assert_eq!(
        run(&format!("{read} z fixed flatput flatdbcommit flatdbtxn >")),
        "\n 1 11 hello\n 8200\n 2"
    );
    assert_eq!(run(&read), "\n 2 11 fixed\n 8200");
    let mut broken = image.clone();
    broken[100] ^= 1;
    broken[4096 + 100] ^= 1;
    std::fs::write(&path, broken).unwrap();
    assert_eq!(
        run(&format!(
            "std/flatsdb.s. flatdbnew k kept flatput {{{file}}} flatdbopen flaterror > k flatget >"
        )),
        "\n invalid-database\n kept"
    );
    std::fs::remove_file(path).unwrap();
}

#[test]
fn slang_tree_capacity_failure_is_reversible() {
    assert_eq!(
        run("std/flatsdb.s. flatdbnew k original flatput flatdbcommit
        {} 65535 padbytes v@ {n~ le8 {~v~} flatputb} put$ 4 put &&&
        flatdbcommit flaterror flatcount flatdbtxn > flatdbrollback flatcount k flatget >"),
        "\n database-full 5 1\n 1 original"
    );
}

#[test]
fn slang_tree_refuses_a_newer_foreign_meta() {
    // Set another table root and reseal slot zero. A valid but unsupported
    // generation must not permit writes over it via the older slot.
    assert_eq!(
        run(
            "std/flatsdb.s. flatdbnew a old flatput flatdbcommit a new flatput flatdbcommit
        flatdbimage db@ {~db~} 4 68 bytepart pre@ {~db~} 73 4023 bytepart tail@
        {~pre~01~tail~} crc32 le32 sum@
        {~db~} 4096 {~db~} bytelen 4096 sub bytepart rest@
        {~sum~~pre~01~tail~~rest~} flatdbload flaterror > a flatget >"
        ),
        "\n unsupported-database\n new"
    );
}

#[test]
fn binary_search_and_var21_boundaries() {
    assert_eq!(run("std/bytes.s. aabbcc BbCc findbytes abcd bc findbytes {} {} findbytes aaaabaab aabaab findbytes >
        16383 var21 16384 var21 65535 var21 2097151 var21 >
        808001 unvar21 ffff7f unvar21 818000 unvar21 2097152 var21 >"),
        "\n 1 -1 0 1\n ff7f 808001 ffff03 ffff7f\n 16384 2097151 varint-error varint-error");
}

#[test]
fn recursive_branches_preserve_right_minima() {
    let image = run("std/flatsdb.s. flatdbnew
        {n~ le8 1000 padbytes n~ le8 999 padbytes flatputb} put$ 44 put &&&
        flatdbcommit flatdbrollback flatdbimage >_");
    let b: Vec<_> = image
        .as_bytes()
        .chunks_exact(2)
        .map(|s| u8::from_str_radix(std::str::from_utf8(s).unwrap(), 16).unwrap())
        .collect();
    fn id(p: &[u8]) -> usize {
        u64::from_le_bytes(p[..8].try_into().unwrap()) as usize
    }
    fn visit(b: &[u8], i: usize, depth: usize, keys: &mut Vec<u8>) {
        let p = &b[i * 4096..(i + 1) * 4096];
        let short = |pos| u16::from_le_bytes([p[pos], p[pos + 1]]) as usize;
        assert_eq!(p[16], 0);
        let n = short(17);
        if depth == 0 {
            assert_eq!(p[4], 10);
            for j in 0..n {
                keys.push(p[16 + short(19 + 2 * j) + 2]);
            }
            return;
        }
        assert_eq!(p[4], 11);
        assert!(n > 0);
        visit(b, id(&p[19..]), depth - 1, keys);
        for j in 0..n {
            let slot = 16 + short(27 + 2 * j);
            let first = keys.len();
            visit(b, id(&p[slot + 1002..]), depth - 1, keys);
            assert_eq!(p[slot + 2], keys[first]);
        }
    }
    let mut keys = Vec::new();
    visit(&b, id(&b[4096 + 64..]), 3, &mut keys);
    assert_eq!(keys, (0..44).collect::<Vec<_>>());
}

#[test]
fn packed_segments_recount_and_recover() {
    assert_eq!(
        run(include_str!("../../examples/flatsdb-packed.s")),
        "\n 1 5 8500\n 2 4 300\n 8200\n 300"
    );
    let path = std::env::temp_dir().join(format!("s3-packed-{}", std::process::id()));
    let file = path.display();
    let src = include_str!("../../examples/flatsdb-packed.s").replacen(
        "flatdbcommit",
        &format!("{{{file}}} flatdbcreate"),
        1,
    );
    run(&src);
    let b = std::fs::read(&path).unwrap();
    let id = |off| u64::from_le_bytes(b[off..off + 8].try_into().unwrap()) as usize;
    for (slot, refs) in [(1, [3, 2, 3]), (0, [2, 1, 2])] {
        let meta = slot * 4096;
        assert_eq!(id(meta + 48), 10000);
        let table = id(meta + 72) * 4096;
        let counts = id(meta + 80) * 4096;
        assert_eq!((b[table + 4], b[counts + 4]), (10, 10));
        for (chunk, expected) in refs.into_iter().enumerate() {
            let value = |base: usize| {
                let pos = base + 26 + 2 * chunk;
                let slot = u16::from_le_bytes(b[pos..pos + 2].try_into().unwrap()) as usize;
                id(base + 16 + slot + 3)
            };
            assert_eq!(value(counts), expected);
            assert_eq!(b[value(table) * 4096 + 4], 5);
        }
    }
    let read=format!("std/flatsdb.s. {{{file}}} flatdbopen flatdbtxn flatcount flatdbsaved > {{music/b}} asbytes flatgetb bytelen >");
    assert_eq!(run(&read), "\n 2 4 300\n 8200");
    for pg in [2, id(72), id(80)] {
        let mut damaged = b.clone();
        damaged[pg * 4096 + 100] ^= 1;
        std::fs::write(&path, damaged).unwrap();
        assert_eq!(run(&read), "\n 1 5 8500\n 8200");
    }
    std::fs::remove_file(&path).unwrap();
}

#[test]
fn shared_ranges_preserve_order_across_commits() {
    // An arena suffix followed by fresh bytes must stay distinguishable from legacy rows.
    assert_eq!(
        run(
            "std/flatsdb.s. flatdbpacked aa 1024 padbytes a@ bb 1024 padbytes b@
        cc 1024 padbytes c@ 01 {~a~~b~} flatputb 02 {~b~~c~} flatputb
        flatdbcommit flatdbsaved > flatdbimage v@ flatnew {~v~} flatdbload
        flatdbtxn 02 flatgetb {~b~~c~} same {1} {0} if >"
        ),
        "\n 1024\n 1 1"
    );
    let src = include_str!("../../examples/flatsdb-segments.s");
    assert_eq!(
        run(&format!(
            "{src}
        {{loop/a}} flatdel flatdbcommit flatdbsaved >
        flatdbrollback {{loop/b}} asbytes flatgetb crc32 >"
        )),
        format!("\n 3072\n {}\n 0\n {}", 0x59c60b6fu32, 0x59c60b6fu32)
    );
}

#[test]
fn incremental_leaf_edits_and_interrupted_publication() {
    let path = std::env::temp_dir().join(format!("s3-incremental-{}", std::process::id()));
    let file = path.display();
    assert_eq!(
        run(&format!(
            "std/flatsdb.s. flatdbnew
        {{n~ le8 n~ le8 950 padbytes flatputb}} fill$ 40 fill &&&
        {{{file}}} flatdbcreate flatdbwritten flatdbreused >
        flatdbcommit flatdbwritten flatdbreused >"
        )),
        "\n 26 0\n 13 10"
    );
    let old = std::fs::read(&path).unwrap();
    let open = format!("std/flatsdb.s. {{{file}}} flatdbopen ");
    let read = format!("{open} flatdbtxn 0a flatgetb 0 1 bytepart >");
    assert_eq!(
        run(&format!(
            "{open} 0a ff 950 padbytes flatputb flatdbcommit flatdbwritten flatdbreused >"
        )),
        "\n 3 9"
    );
    let new = std::fs::read(&path).unwrap();
    let changed: Vec<_> = old
        .chunks_exact(4096)
        .zip(new.chunks_exact(4096))
        .enumerate()
        .filter(|(_, (a, b))| a != b)
        .map(|(i, _)| i)
        .collect();
    assert_eq!(changed, [1, 7, 25]);
    assert_eq!(run(&read), "\n 3 ff");
    // Simulate an interruption after writing the leaf and commit list,
    // but before the metadata block becomes visible.
    let mut staged = new.clone();
    staged[4096..8192].copy_from_slice(&old[4096..8192]);
    std::fs::write(&path, staged).unwrap();
    assert_eq!(run(&read), "\n 2 0a");
    std::fs::write(&path, new).unwrap();
    assert_eq!(
        run(&format!(
            "{open} 00 aa 950 padbytes flatputb 27 bb 950 padbytes flatputb
        flatdbcommit flatdbreused > flatdbrollback
        00 flatgetb 0 1 bytepart 27 flatgetb 0 1 bytepart >
        27 cc flatputb flatdbcommit flatdbreused > flatdbrollback 27 flatgetb >"
        )),
        "\n 8\n aa bb\n 0\n cc"
    );
    std::fs::remove_file(path).unwrap();
}

#[test]
fn patch_checks_input_before_writing() {
    let path = std::env::temp_dir().join(format!("s3-patch-{}", std::process::id()));
    let file = path.display();
    std::fs::write(&path, [0, 1, 2, 3]).unwrap();
    assert_eq!(
        run(&format!(
            "std/bytes.s. {{{file}}} 00010203 0102 2 0 patchbytes >
        {{{file}}} 00010203 aabbccdd 2 2 patchbytes >
        {{{file}}} ffffffff aabbccdd 2 0 patchbytes >
        {{{file}}} 00010203 0001ccdd 2 0 patchbytes >"
        )),
        "\n invalid block layout\n invalid block layout\n file changed\n 1"
    );
    assert_eq!(std::fs::read(&path).unwrap(), [0, 1, 0xcc, 0xdd]);
    std::fs::remove_file(path).unwrap();
}

#[test]
fn gematria_orders_ties_and_invalidates_on_edit_and_rollback() {
    assert_eq!(
        run(include_str!("../../examples/flatsdb-gem.s")),
        "\n 3 door 3 coin 3 ring\n 24 door 51 coin 51 ring\n 3 coin 3 ring\n 3 door 3 coin 3 ring"
    );
    assert_eq!(run("std/flatgem.s. flatdbpacked
        41 00ff flatputb 42 0100 flatputb 43 {} flatputb 44 61 flatputb ff abcd flatputb
        bs 0 257 flatgemb > ibs 0 600 flatgemb > os 0 10 flatgemb >
        os 0 0 flatgem flaterror > bad 1 2 flatgem flaterror > os 5 3 flatgem flaterror >
        ff flatdelb os 0 0 flatgem >"),
        "\n 0 43 3 42 98 44 257 41\n 0 43 136 ff 159 44 257 41 511 42\n 0 41 0 42 0 43 0 ff 1 44\n invalid-utf8\n invalid-measure\n invalid-range\n 0 A 0 B 0 C");
}

#[test]
fn gematria_matches_reference_scores_on_binary_values() {
    let mut src = String::from("std/flatgem.s. flatdbnew\n");
    let mut buckets = [vec![], vec![], vec![], vec![]];
    for i in (0..27usize).rev() {
        let v: Vec<u8> = (0..(i * 11 % 31))
            .map(|x| (x * 29 + i * 53) as u8)
            .collect();
        let key = format!("{i:02x}");
        let data: String = v.iter().map(|b| format!("{b:02x}")).collect();
        src.push_str(&format!("{{{key}}} {{{data}}} flatputb\n"));
        let letters: Vec<_> = v.iter().filter(|b| b.is_ascii_alphabetic()).collect();
        let os: usize = letters
            .iter()
            .map(|b| (b.to_ascii_lowercase() - 96) as usize)
            .sum();
        let bs: usize = v.iter().map(|b| *b as usize + 1).sum();
        for (j, score) in [os, 27 * letters.len() - os, bs, 257 * v.len() - bs]
            .into_iter()
            .enumerate()
        {
            buckets[j].push((
                score,
                if j < 2 { letters.len() } else { v.len() },
                key.clone(),
            ));
        }
    }
    let mut expected = String::new();
    for (m, mut rows) in ["os", "rs", "bs", "ibs"].into_iter().zip(buckets) {
        rows.sort();
        for (lo, hi) in [(0, 10000), (4, 80), (100, 1900)] {
            src.push_str(&format!("{m} {lo} {hi} flatgemb >\n"));
            expected.push('\n');
            for (sum, _, key) in &rows {
                if (lo..=hi).contains(sum) {
                    expected.push_str(&format!(" {sum} {key}"));
                }
            }
        }
    }
    assert_eq!(run(&src), expected);
}

#[test]
fn transformed_borrows_roundtrip_and_match_the_archived_reader() {
    let src = include_str!("../../examples/flatsdb-views.s");
    assert_eq!(run(src), "\n 20485\n 1 416581236");
    let v11 = src
        .replace("flatdbxor", "flatdbpacked")
        .replace("05 {~sample~} 17 viewbytes flatputb", "")
        .replace("06 {~sample~} 298 viewbytes flatputb", "")
        .replace(
            "06 flatgetb crc32",
            "01 flatgetb crc32 02 flatgetb crc32 03 flatgetb crc32 04 flatgetb crc32",
        );
    assert_eq!(
        run(&v11),
        format!(
            "\n 12291\n 1 {} {} {} {}",
            0x40943629, 0x1578c254, 0xe7c5582fu32, 0xb229ac52u32
        )
    );
    for (mode, a, b) in [("flatdbpacked", 511, 256), ("flatdbxor", 298, 67)] {
        assert_eq!(run(&format!("std/flatsdb.s. {mode}
        0012abcc 1024 padbytes a@ 1375aa 1024 padbytes b@
        01 {{~a~~b~}} flatputb
        {{~b~}} {a} viewbytes c@ {{~a~}} {b} viewbytes d@
        02 {{~c~~d~}} flatputb flatdbcommit flatdbsaved >
        flatdbrollback flatdbtxn 02 flatgetb {{~c~~d~}} same {{1}} {{0}} if >
        01 flatdelb flatdbcommit flatdbrollback flatdbsaved 02 flatgetb {{~c~~d~}} same {{1}} {{0}} if >")),
        "\n 2048\n 1 1\n 0 1");
    }
}

#[test]
fn xor_search_checks_every_delta() {
    assert_eq!(
        run("std/bytes.s. 00000000010203 fffefdfc findxor
        00ab12 255 viewbytes 00ab12 reversebytes aa00ab12 ff54ed findxor >
        00 11 findxor {} 11 findxor {} {} findxor 000102 000103 findxor >
        12 512 viewbytes ab c findxor >"),
        "\n 3 ff54ed 12ab00 1\n 0 -1 0 -1\n invalid byte transform invalid hex"
    );
}

#[test]
fn point_reads_check_only_the_selected_path_and_preserve_edits() {
    let path = std::env::temp_dir().join(format!("s3-peek-{}", std::process::id()));
    let f = path.display();
    assert_eq!(
        run(&format!(
            "std/flatread.s. flatdbnew
        {{n~ le8 1000 padbytes n~ le8 999 padbytes flatputb}} put$ 44 put &&&
        {{{f}}} flatdbcreate 2b 1000 padbytes ff 999 padbytes flatputb
        {{{f}}} 2b 1000 padbytes flatpeekb 0 1 bytepart flatpeekreads flatpeektxn >
        2b 1000 padbytes flatgetb 0 1 bytepart >
        {{{f}}} ff flatpeekb drop flaterror >
        flatdbcommit flatdbtxn flatdbreused >"
        )),
        "\n 2b 8 1\n ff\n missing\n 2 21"
    );
    let mut b = std::fs::read(&path).unwrap();
    b[2 * 4096 + 100] ^= 1;
    std::fs::write(&path, b).unwrap();
    assert_eq!(
        run(&format!(
            "std/flatread.s.
        {{{f}}} 2b 1000 padbytes flatpeekb 0 1 bytepart >
        {{{f}}} 00 1000 padbytes flatpeekb drop flaterror >"
        )),
        "\n ff\n invalid-database"
    );
    std::fs::remove_file(&path).unwrap();
    for (mode, len, reads) in [("flatdbnew", 8200, 8), ("flatdbxor", 4097, 7)] {
        assert_eq!(run(&format!("std/flatread.s. {mode}
            01ab2345ff01 {len} padbytes a@
            01 {{~a~}} flatputb 02 {{~a~}} 298 viewbytes flatputb
            {{{f}}} flatdbcreate {{{f}}} 02 flatpeekb {{~a~}} 298 viewbytes same {{1}} {{0}} if flatpeekreads >")),format!("\n 1 {reads}"));
        std::fs::remove_file(&path).unwrap();
    }
}

#[test]
fn full_squares_borrow_unaligned_ranges_and_cross_physical_pages() {
    assert_eq!(
        run("std/bytes.s. 0001107f80ff squarebytes >"),
        "\n 000001000001013f004001fe"
    );
    assert_eq!(
        run(include_str!("../../examples/flatsdb-square.s")),
        "\n 1113\n 1 3291249441"
    );
    let p = std::env::temp_dir().join(format!("s3-square-{}", std::process::id()));
    let f = p.display();
    assert_eq!(run(&format!("std/flatread.s. flatdbsquare
        12ab45fe 4080 padbytes a@ 807f0966 800 padbytes b@
        01 {{~a~~b~}} flatputb
        {{~a~~b~}} squarebytes 7901 1024 bytepart 298 viewbytes c@
        09aa1145 1024 padbytes d@ 02 {{~c~~d~}} flatputb
        {{{f}}} flatdbcreate flatdbsaved >
        flatdbrollback flatdbtxn 02 flatgetb {{~c~~d~}} same {{1}} {{0}} if >
        {{{f}}} 02 flatpeekb {{~c~~d~}} same {{1}} {{0}} if >
        01 flatdelb flatdbcommit flatdbrollback flatdbsaved 02 flatgetb {{~c~~d~}} same {{1}} {{0}} if >")),
        "\n 1024\n 1 1\n 1\n 0 1");
    std::fs::remove_file(p).unwrap();
}

#[test]
fn direct_writes_relocate_branch_links_and_reject_stale_edits() {
    let p = std::env::temp_dir().join(format!("s3-poke-{}", std::process::id()));
    let f = p.display();
    assert_eq!(
        run(&format!(
            "std/flatwrite.s. flatdbnew
        {{n~ le8 n~ le8 950 padbytes flatputb}} fill$ 40 fill &&&
        {{{f}}} flatdbcreate flatdbcommit
        {{{f}}} 0a ff 950 padbytes 2 flatpokeb flatpoketxn flatpokewritten >
        0a flatgetb 0 1 bytepart >
        {{{f}}} 0a aa 950 padbytes 2 flatpokeb flaterror >
        {{{f}}} 0a 00 3 flatpokeb flaterror >
        flatdbcommit flaterror >
        {{{f}}} flatdbopen flatdbtxn 0a flatgetb 0 1 bytepart >"
        )),
        "\n 3 3\n 0a\n stale-transaction\n width-changed\n file changed\n 3 ff"
    );
    std::fs::remove_file(&p).unwrap();
    assert_eq!(
        run(&format!(
            "std/flatwrite.s. flatdbnew
        {{n~ le8 1000 padbytes n~ le8 999 padbytes flatputb}} put$ 44 put &&&
        {{{f}}} flatdbcreate {{{f}}} 2b 1000 padbytes ff 999 padbytes 1 flatpokeb flatpoketxn >
        {{{f}}} flatdbopen flatdbtxn 2b 1000 padbytes flatgetb 0 1 bytepart >"
        )),
        "\n 2\n 2 ff"
    );
    std::fs::remove_file(p).unwrap();
}

#[test]
fn guarded_batches_validate_before_writing() {
    let p = std::env::temp_dir().join(format!("s3-batch-{}", std::process::id()));
    let f = p.display();
    std::fs::write(&p, [1, 2, 3, 4]).unwrap();
    assert_eq!(
        run(&format!(
            "std/bytes.s.
        {{{f}}} 00 2 000001000000 batchbytes >
        {{{f}}} 01 2 000001000000010000000000 batchbytes >
        {{{f}}} 01 2 0000010000000000000001000200010000 batchbytes >
        {{{f}}} 0 0 readbytes >"
        )),
        "\n file changed\n overlapping block plan\n invalid patch range\n 01020304"
    );
    std::fs::remove_file(p).unwrap();
}

#[test]
fn gem_index_sidecars_are_bound_to_checkpoint_and_measure() {
    for (id, m) in ["os", "rs", "bs", "ibs"].iter().enumerate() {
        let p = std::env::temp_dir().join(format!("s3-gem-{id}-{}", std::process::id()));
        let f = p.display();
        let setup =
            "std/flatgem.s. flatdbnew {ring} {Ab} flatput {door} {C!} flatput {coin} {ba} flatput flatdbcommit";
        let query = format!("{m} 0 999 flatgem >");
        let expected = run(&format!("{setup} {query}"));
        assert_eq!(
            run(&format!(
                "{setup} {{{f}}} {m} flatgemsave flatdbrollback
            {{{f}}} flatgemload flatgemcached > {query}
            ring Q flatput {{{f}}} flatgemload flaterror >
            flatdbcommit {{{f}}} flatgemload flaterror >"
            )),
            format!("\n {}{expected}\n uncommitted-edits\n stale-index", id + 1)
        );
        let mut data = std::fs::read(&p).unwrap();
        assert_eq!(data.len(), 44);
        data[22] ^= 1;
        std::fs::write(&p, data).unwrap();
        assert_eq!(
            run(&format!("{setup} {{{f}}} flatgemload flaterror > {query}")),
            format!("\n invalid-index{expected}")
        );
        std::fs::remove_file(p).unwrap();
    }
}

#[test]
fn shared_paths_keep_unmodified_pages_and_recover_previous_map() {
    let p = std::env::temp_dir().join(format!("s3-share-{}", std::process::id()));
    let f = p.display();
    let open=format!("std/flatwrite.s. {{{f}}} flatdbopen flatdbtxn 0a flatgetb 0 1 bytepart 27 flatgetb 0 1 bytepart >");
    assert_eq!(
        run(&format!(
            "std/flatwrite.s. flatdbshared
        {{n~ le8 n~ le8 950 padbytes flatputb}} fill$ 40 fill &&&
        {{{f}}} flatdbcreate flatdbtxn flatdbwritten >"
        )),
        "\n 1 26"
    );
    let first = std::fs::read(&p).unwrap();
    let poke = |key: &str, b: &str, tx: u32| {
        run(&format!("std/flatwrite.s. {{{f}}} {key} {b} 950 padbytes {tx} flatpokeb flatpoketxn flatpokewritten flatpokeshared flatpeekreads >"))
    };
    assert_eq!(poke("0a", "ff", 1), "\n 2 3 10 6");
    let second = std::fs::read(&p).unwrap();
    let changes = |a: &[u8], b: &[u8]| {
        a.chunks_exact(4096)
            .zip(b.chunks_exact(4096))
            .enumerate()
            .filter_map(|(i, (a, b))| (a != b).then_some(i))
            .collect::<Vec<_>>()
    };
    assert_eq!(changes(&first, &second), [0, 2, 9]);
    assert_eq!(poke("27", "aa", 2), "\n 3 3 10 6");
    let mut third = std::fs::read(&p).unwrap();
    assert_eq!(changes(&second, &third), [1, 3, 23]);
    assert_eq!(run(&open), "\n 3 ff aa");
    third[23 * 4096 + 300] ^= 1;
    std::fs::write(&p, &third).unwrap();
    assert_eq!(run(&open), "\n 2 ff 27");
    assert_eq!(
        run(&format!(
            "{open} 05 bb 950 padbytes flatputb flatdbcommit flatdbtxn flatdbreused >
        flatdbrollback flatdbtxn 05 flatgetb 0 1 bytepart >"
        )),
        "\n 2 ff 27\n 3 10\n 3 bb"
    );
    std::fs::remove_file(p).unwrap();
}

#[test]
fn shared_keys_and_cubed_values_survive_deletion_and_direct_reads() {
    let p = std::env::temp_dir().join(format!("s3-cube-{}", std::process::id()));
    let f = p.display();
    let src = include_str!("../../examples/flatsdb-shared.s")
        .replace("std/flatsdb.s.", "std/flatwrite.s.")
        .replace("flatdbcommit", &format!("{{{f}}} flatdbcreate"));
    assert_eq!(run(&format!("{src}
        {{{f}}} {{~second~}} flatpeekb crc32 >
        {{{f}}} {{~first~}} {{~second~}} 1 flatpokeb flaterror >
        {{~first~}} flatdelb flatdbcommit flatdbrollback flatdbtxn flatcount {{~second~}} flatgetb crc32 >")),
        "\n 525\n 1 2\n 1781130536\n 1781130536\n requires-inline-value\n 2 1 1781130536");
    std::fs::remove_file(p).unwrap();
    assert_eq!(
        run(
            "std/bytes.s. 000102ff cubebytes ff 8 powerbytes 0123 1 powerbytes >
        11 0 powerbytes 22 9 powerbytes >"
        ),
        "\n 000000010000080000ff02fd 01f81bc845c81bf8 0123\n invalid byte power invalid byte power"
    );
}

#[test]
fn shared_point_edits_keep_pooled_key_routes() {
    let p = std::env::temp_dir().join(format!("s3-shkey-{}", std::process::id()));
    let f = p.display();
    assert_eq!(
        run(&format!(
            "std/flatwrite.s. flatdbshared
        0123456789abcdef 600 padbytes base@
        {{n~ le8 marker@ {{~marker~~base~}} n~ le8 flatputb}} put$ 10 put &&&
        {{{f}}} flatdbcreate {{{f}}} {{09~base~}} aa 1 flatpokeb flatpoketxn flatpokewritten >
        {{{f}}} flatdbopen flatdbtxn {{09~base~}} flatgetb >
        flatdbcommit flatdbtxn flatdbwritten >"
        )),
        "\n 2 3\n 2 aa\n 3 2"
    );
    std::fs::remove_file(p).unwrap();
}

#[test]
fn word_cubes_keep_all_carries_and_word_boundaries() {
    assert_eq!(
        run(include_str!("../../examples/word-cubes.s")),
        "\n 000000010000000000080000\n ffffff020000fdffff\n ffffffff02000000fdffffff"
    );
    assert_eq!(
        run("std/integers.s. ff 2 cubewords 11 0 cubewords xx cubeint {} cubeint >"),
        "\n integer-width-error integer-width-error integer-width-error integer-width-error"
    );
    assert_eq!(
        run(&format!("std/integers.s. {} cubeint >", "ff".repeat(64))),
        format!(
            "\n {}02{}fd{}",
            "ff".repeat(64),
            "00".repeat(63),
            "ff".repeat(63)
        )
    );
}

#[test]
fn shared_resize_keeps_a_non_greedy_leaf_boundary() {
    let p = std::env::temp_dir().join(format!("s3-resize-{}", std::process::id()));
    let f = p.display();
    assert_eq!(
        run(&format!(
            "std/flatwrite.s. flatdbshared
        {{n~ le8 n~ le8 950 padbytes flatputb}} fill$ 40 fill &&&
        {{{f}}} flatdbcreate flatdbnew draft unsaved flatput
        {{{f}}} 0A 01 1 flatupdateb flatpoketxn flatpokewritten flatpokeshared flatpeekreads >
        draft flatget > {{{f}}} flatdbopen flatdbtxn 0a flatgetb >
        {{{f}}} 0a 01 130 padbytes 2 flatupdateb flatpoketxn flatpokeshared >
        {{{f}}} flatdbopen flatdbtxn 0a flatgetb bytelen >
        {{{f}}} 0a 00 2 flatupdateb flaterror >"
        )),
        "\n 2 3 10 6\n unsaved\n 2 01\n 3 10\n 3 130\n stale-transaction"
    );
    std::fs::remove_file(p).unwrap();
}

#[test]
fn shared_update_splits_and_rebuilds_shared_ranges_without_losing_drafts() {
    let p = std::env::temp_dir().join(format!("s3-repack-{}", std::process::id()));
    let f = p.display();
    assert_eq!(
        run(&format!(
            "std/flatwrite.s. flatdbshared
        {{n~ le8 n~ le8 800 padbytes flatputb}} fill$ 10 fill &&&
        {{{f}}} flatdbcreate flatdbwritten >
        flatdbnew draft before flatput flatdbcommit draft after flatput
        {{{f}}} 03 01 999 padbytes 1 flatupdateb flatpoketxn flatpokewritten >
        {{{f}}} 03 0112 5000 padbytes 2 flatupdateb flatpoketxn >
        {{{f}}} 04 0112 5000 padbytes 3 flatupdateb flatpoketxn >
        {{{f}}} 03 ff 5300 padbytes 4 flatupdateb flatpoketxn >
        draft flatget > flatdbrollback draft flatget >
        {{{f}}} flatdbopen flatdbtxn flatcount 03 flatgetb bytelen 04 flatgetb 0 2 bytepart >
        {{{f}}} 03 {{}} 5 flatupdateb flatpoketxn >
        {{{f}}} flatdbopen flatdbtxn 03 flatgetb bytelen 04 flatgetb bytelen >"
        )),
        "\n 10\n 2 12\n 3\n 4\n 5\n after\n before\n 5 10 5300 0112\n 6\n 6 0 5000"
    );
    std::fs::remove_file(p).unwrap();
}

#[test]
fn tagged_indices_preserve_the_stack_and_reject_invalid_fields() {
    assert_eq!(run("std/bytes.s. sentinel 0 0 tag15 32 1 tag15 32767 0 tag15 32767 1 tag15 >
        sentinel 0000 untag15 2080 untag15 ffff untag15 >
        32768 0 tag15 0 2 tag15 -1 1 tag15 1 bad tag15 >
        00 untag15 zzzz untag15 000000 untag15 >"),
        "\n sentinel 0000 2080 ff7f ffff\n sentinel 0 0 32 1 32767 1\n tag-error tag-error tag-error tag-error\n tag-error tag-error tag-error");
}

#[test]
fn zip_entries_are_checked_before_publication() {
    let empty = "504b0506000000000000000000000000000000000000";
    assert_eq!(run("std/zip.s. zipnew zipbytes >"), format!("\n {empty}"));
    for (entries, reason) in [
        ("{} {} zipadd", "invalid-name"),
        ("{/abs} {} zipadd", "invalid-name"),
        ("{a/../b} {} zipadd", "invalid-name"),
        ("{a//b} {} zipadd", "invalid-name"),
        ("{c:/path} {} zipadd", "invalid-name"),
        ("{a} ff zipadd {a} 00 zipadd", "duplicate-name"),
        ("{a} ff zipadd {a/b} 00 zipadd", "path-conflict"),
        ("{a/b} ff zipadd {a} 00 zipadd", "path-conflict"),
        ("{a} {xz} zipadd", "invalid-hex"),
    ] {
        let src = format!("std/zip.s. zipnew {entries} {{other}} 00 zipadd ziperror > zipbytes > zipnew zipbytes >");
        assert_eq!(run(&src), format!("\n {reason}\n \n {empty}"), "{entries}");
    }
}

#[test]
fn archive_formats_share_checks_and_preserve_errors() {
    assert_eq!(run("std/all.s. {} gzipbytes >"), "\n 1f8b08000000000000ff03000000000000000000");
    assert_eq!(run("std/gzip.s. zz gzipbytes >!"), "\n invalid hex");
    assert_eq!(run("std/tar.s. tarnew tarbytes bytelen >"), "\n 1024");
    for (bad, reason) in [
        ("{../x} ff taradd", "invalid-name"),
        ("{dir} ff taradd {dir/a} ff taradd", "path-conflict"),
        ("{a} {} taradd {a} 01 taradd", "duplicate-name"),
        ("{odd} 123 taradd", "invalid-hex"),
    ] {
        assert_eq!(run(&format!("std/tar.s. tarnew {bad} tarerror > tgzbytes >!")), format!("\n {reason}\n "));
    }
    let new = "std/epub.s. {id} {en} {Book} {Author} epubnew";
    assert_eq!(run(&format!("{new} epubbytes drop epuberror >")), "\n empty-book");
    assert_eq!(run(&format!("{new} 00 epubcover epuberror >")), "\n expected-png");
    assert_eq!(run(&format!("{new} {{}} {{body}} epubchapter epuberror >")), "\n missing-heading");
}
