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

use std::fs;

fn path(name: &str) -> String {
    std::env::temp_dir()
        .join(format!("s3-stage-{name}-{}", std::process::id()))
        .display()
        .to_string()
}

fn stage(src: &str) -> String {
    run(&format!("std/flatstage.s. {src}"))
}

#[test]
fn staged_batches_are_raw_ordered_and_guarded() {
    let p = path("log");
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstagecreate
        a one flatput a two flatput b {{}} flatput 00ff ff00 flatputb
        a flatget flatstagepending > flatstagecommit flatstageseq flatstagepending >
        flatstagecommit flatstageseq >"
        )),
        "\n two 4\n 1 0\n 1"
    );
    let first = fs::read(&p).unwrap();
    assert_eq!(&first[..8], b"FLATSTG1");
    assert_eq!(&first[36..44], &[1, 0, 0, 0, 4, 0, 0, 0]);
    assert!(first.windows(3).any(|s| s == b"one"));
    assert_eq!(stage(&format!("{{{p}}} flatstageopen a flatget 00ff flatgetb >
        b flatget {{present}} {{absent}} if >
        a flatdel missing flatdel flaterror flatstagepending >
        flatdbcommit flaterror > flatdbrollback flaterror >
        flatstagepack flaterror > flatstagecommit flatstageseq flatstagepacked >")),
        "\n two ff00\n  present\n missing 1\n use-flatstagecommit\n use-flatstageopen\n uncommitted-edits\n 2 0");
    let later = fs::read(&p).unwrap();
    assert!(later.starts_with(&first));
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstageopen a flatget flaterror flatcount >"
        )),
        "\n  missing 2"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn every_torn_batch_prefix_recovers_only_complete_frames() {
    let p = path("tear");
    stage(&format!(
        "{{{p}}} flatstagecreate k old flatput flatstagecommit"
    ));
    let prefix = fs::read(&p).unwrap();
    stage(&format!(
        "{{{p}}} flatstageopen k new flatput z last flatput flatstagecommit"
    ));
    let all = fs::read(&p).unwrap();
    for cut in prefix.len()..all.len() {
        fs::write(&p, &all[..cut]).unwrap();
        assert_eq!(
            stage(&format!(
                "{{{p}}} flatstageopen flatstageseq flatstagetail flatstagebacklog k flatget flatcount >"
            )),
            format!("\n 1 {} {} old 1", cut - prefix.len(), prefix.len() - 24),
            "cut {cut}"
        );
        assert_eq!(fs::read(&p).unwrap(), &all[..cut]);
    }
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstageopen k fixed flatput flatstagecommit flaterror >
        flatstagerepair flatstagetail flatstagebacklog > flatstagecommit flatstageseq >
        {{{p}}} flatstageopen k flatget flatcount >"
        )),
        "\n repair-tail\n 0 29\n 2\n fixed 1"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn damaged_frames_preserve_a_different_session() {
    let p = path("bad");
    let q = path("live");
    stage(&format!(
        "{{{p}}} flatstagecreate k old flatput flatstagecommit
        k new flatput flatstagecommit"
    ));
    let good = fs::read(&p).unwrap();
    stage(&format!(
        "{{{q}}} flatstagecreate x saved flatput flatstagecommit"
    ));
    for i in [0, 8, 20, 24, 28, 32, 36, good.len() - 1] {
        let mut bad = good.clone();
        bad[i] ^= 1;
        fs::write(&p, &bad).unwrap();
        assert_eq!(
            stage(&format!(
                "{{{q}}} flatstageopen x draft flatput {{{p}}} flatstageopen
            flaterror flatstagepending flatstageseq x flatget >"
            )),
            "\n invalid-stage 1 1 draft",
            "at {i}"
        );
    }
    let mut gap = good[..24].to_vec();
    gap.extend_from_slice(&good[53..]);
    fs::write(&p, gap).unwrap();
    assert_eq!(
        stage(&format!(
            "{{{q}}} flatstageopen x draft flatput {{{p}}} flatstageopen
        flaterror flatstagepending x flatget > flatstagecommit flatstageseq >"
        )),
        "\n invalid-stage 1 draft\n 2"
    );
    fs::remove_file(p).unwrap();
    fs::remove_file(q).unwrap();
}

#[test]
fn packing_survives_deletion_of_the_original_borrowed_value() {
    let p = path("pack");
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstagecreate
        01 00ff 5000 padbytes flatputb 02 00ff 5000 padbytes flatputb flatstagecommit
        flatstagepack flatstagepacked flatdbsaved >
        {{{p}}} flatstageopen 01 flatdelb 03 ff10 flatputb flatstagecommit flatstageseq >
        {{{p}}} flatstageopen flatstagepacked flatcount 02 flatgetb bytelen >
        flatstagepack flatstagepacked >
        {{{p}}} flatstageopen flatstageseq flatcount 03 flatgetb 02 flatgetb 0 2 bytepart >"
        )),
        "\n 1 5000\n 2\n 1 2 5000\n 2\n 2 2 ff10 00ff"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn stale_append_and_stale_pack_cannot_replace_a_newer_batch() {
    let p = path("race");
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstagecreate k first flatput flatstagecommit
        {{{p}}} 0 0 readbytes base@ {{{p}}} {{~base~}} 00 appendbytes >
        flatstagepack flaterror flatstagepacked flatdbtxn > k next flatput flatstagecommit flaterror flatstagepending >
        {{{p}}} flatstageopen flatstagetail k flatget >"
        )),
        "\n 56\n file changed 0 0\n file changed 1\n 1 first"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn rollback_discards_local_edits_before_and_after_packing() {
    let p = path("rollback");
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstagecreate
        {{n~ le8 n~ le16 flatputb}} addrow$ 130 addrow &&&
        flatstagecommit flatstageseq flatstagebytes flatcount >
        00 flatdelb flatstagepending flatcount >
        flatstagerollback flatstagepending flatcount 00 flatgetb 81 flatgetb >
        flatstagepack flatstagepacked > 00 01 flatputb flatstagerollback 00 flatgetb >"
        )),
        "\n 1 1084 130\n 1 129\n 0 130 0000 8100\n 1\n 0000"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn identical_size_conflicts_and_reserved_writers_prevent_append() {
    let p = path("append");
    fs::write(&p, [0x01, 0xfe]).unwrap();
    assert_eq!(
        stage(&format!("{{{p}}} 01ff 12 appendbytes >")),
        "\n file changed"
    );
    fs::write(format!("{p}.pending"), b"locked").unwrap();
    assert_eq!(
        stage(&format!(
            "{{{p}}} 01fe 12 appendbytes {{success}} {{rejected}} if >"
        ))
        .ends_with(" rejected"),
        true
    );
    assert_eq!(fs::read(&p).unwrap(), [0x01, 0xfe]);
    assert_eq!(fs::read(format!("{p}.pending")).unwrap(), b"locked");
    fs::remove_file(format!("{p}.pending")).unwrap();
    assert_eq!(stage(&format!("{{{p}}} 01FE 12 appendbytes >")), "\n 3");
    assert_eq!(fs::read(&p).unwrap(), [0x01, 0xfe, 0x12]);
    fs::remove_file(p).unwrap();
}

fn background(src: &str) -> String {
    run(&format!("std/flatpack.s. {src}"))
}

#[test]
fn pack_preserves_later_batches_and_foreground_drafts() {
    let p = path("async");
    let src = include_str!("../../examples/flatsdb-background.s").replace("workshop.stage", &p);
    assert_eq!(run(&src), "\n 1 2 1\n 1 3 2 open pick");
    assert_eq!(
        background(&format!(
            "{{{p}}} flatstageopen flatpackstart
        flatpackstart flaterror > flatpackwait flatstagepacked >
        flatpackstart flatpackbusy > flatpackwait flaterror >
        {{door}} {{closed}} flatput flatstagecommit flatstagepack flatstagepacked >
        {{{p}}} flatstageopen door flatget flatcount >"
        )),
        "\n pack-in-progress\n 3\n 0\n \n 4\n closed 2"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn canceled_and_stale_workers_never_publish() {
    let p = path("cancel");
    let q = path("changed");
    background(&format!(
        "{{{p}}} flatstagecreate a one flatput flatstagecommit"
    ));
    let original = fs::read(&p).unwrap();
    assert_eq!(
        background(&format!(
            "{{{p}}} flatstageopen flatpackstart flatpackcancel
        flatpackwait flatpackbusy flatstagepacked >
        flatpackstart {{{q}}} flatstagecreate flatpackwait flaterror flatpackbusy flatcount >"
        )),
        "\n 0 0\n pack-conflict 0 0"
    );
    assert_eq!(fs::read(&p).unwrap(), original);
    assert_eq!(fs::metadata(&q).unwrap().len(), 24);
    assert_eq!(
        background(&format!(
            "{{{p}}} flatstageopen flatpackstart
        {{{p}}} 0 0 readbytes prev@ {{{p}}} {{~prev~}} 00 appendbytes drop
        flatpackwait flaterror flatpackbusy flatstagepacked >
        {{{p}}} flatstageopen flatstagetail a flatget >"
        )),
        "\n file changed 0 0\n 1 one"
    );
    fs::remove_file(p).unwrap();
    fs::remove_file(q).unwrap();
}

#[test]
fn polled_packing_keeps_borrowers_and_can_be_repeated() {
    let p = path("poll");
    assert_eq!(
        background(&format!(
            "{{{p}}} flatstagecreate
        01 00ff 5000 padbytes flatputb 02 00ff 5000 padbytes flatputb flatstagecommit
        flatpackstart 01 flatdelb flatstagecommit
        flatpackpoll flatpackwait flatstagepacked flatstageseq flatdbsaved >
        {{{p}}} flatstageopen 02 flatgetb bytelen flatcount >
        flatpackstart flatpackwait flatstagepacked flatpackbusy >
        {{{p}}} flatstageopen 02 flatgetb bytelen flatcount >"
        )),
        "\n 1 2 5000\n 5000 1\n 2 0\n 5000 1"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn worker_poll_reads_text_without_evaluating_it() {
    assert_eq!(
        run("std/core.s t threads~ 0 reply t_read {~reply~} >
        {{123 boom#} out@} threads~ <t threads~ 1 reply t_read {~reply~} >
        threads~ -t threads~ 0 reply t_read {~reply~} >"),
        "\n worker-busy\n 123 boom#\n invalid-worker"
    );
}

#[test]
fn aho_search_tracks_staged_edits_and_reports_overlapping_ids() {
    assert_eq!(
        run(include_str!("../../examples/flatsdb-search.s")),
        "\n room/a 0 0\n room/a 3 0\n room/a 1 1\n room/a 0 2\n room/a 3 2\n room/a 1 3"
    );
    let p = path("search");
    assert_eq!(
        stage(&format!(
            "std/flatsearch.s. {{{p}}} flatstagecreate
        a ababa flatput b beta flatput flatstagecommit flatstagepack
        aba flatpattern {{}} flatsearch flathit >
        a gone flatput flathit flaterror > b aba flatput flatstagecommit
        {{{p}}} flatstageopen {{}} flatsearch flathit > flathit flaterror >
        flatsearchnew {{}} flatpattern {{}} flatsearch flathit flaterror >"
        )),
        "\n a 0 0\n  0 0 cursor-invalid\n b 0 0\n  0 0 end\n  0 0 end"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn aho_matches_byte_reference_across_blocks_without_crossing_values() {
    let patterns: &[&[u8]] = &[
        b"aa",
        b"a",
        b"baa",
        b"",
        b"aaa",
        b"aa",
        b"ab",
        b"\xff",
        b"\xff\xff",
        b"baaaa",
    ];
    let mut seed = 456u32;
    let random: Vec<u8> = (0..180)
        .map(|_| {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            b"abc"[(seed >> 16) as usize % 3]
        })
        .collect();
    let values = [
        [vec![0; 127], b"baaaaab".to_vec()].concat(),
        b"aa\xff\xff\xff".to_vec(),
        random,
    ];
    let hex = |bytes: &[u8]| bytes.iter().map(|b| format!("{b:02x}")).collect::<String>();
    let mut source = String::from("std/flatsearch.s. flatdbshared ");
    for pat in patterns {
        source.push_str(&format!("{{{}}} flatpatternb ", hex(pat)));
    }
    let mut ids: Vec<_> = (0..patterns.len()).collect();
    ids.sort_by_key(|&i| std::cmp::Reverse(patterns[i].len()));
    let mut expected = String::new();
    for (key, value) in values.iter().enumerate() {
        source.push_str(&format!("{key:02x} {} flatputb ", hex(value)));
        for end in 1..=value.len() {
            for &id in &ids {
                let pat = patterns[id];
                if !pat.is_empty() && value[..end].ends_with(pat) {
                    expected.push_str(&format!("\n {key:02x} {id} {}", end - pat.len()));
                }
            }
        }
    }
    source.push_str("{} flatsearchb {flathitb offset@ id@ key@} {{~key~} {~id~} {~offset~} >} while flaterror >");
    assert_eq!(run(&source), expected + "\n end");
}

#[test]
fn lost_worker_and_binary_replies_stay_data() {
    let p = path("lost");
    assert_eq!(
        background(&format!(
            "{{{p}}} flatstagecreate a one flatput flatstagecommit
        flatpackstart threads~ -t flatpackwait flaterror flatpackbusy flatstagepacked >
        {{{p}}} flatstageopen a flatget flatstageseq >"
        )),
        "\n invalid-worker 0 0\n one 1"
    );
    fs::remove_file(p).unwrap();
    assert_eq!(
        run("std/bytes.s t {006100 astext out@} threads~ <t
        threads~ 1 result t_read std/bytes.s. {~result~} asbytes > threads~ -t"),
        "\n 006100"
    );
}

#[test]
fn scheduler_counts_only_committed_suffix_and_preserves_drafts() {
    let p = path("schedule");
    assert_eq!(
        stage(&format!(
            "std/flatpack.s. {{{p}}} flatstagecreate
            flatpacktick flatpackbusy flatstagebacklog >
            a b flatput flatstagecommit
            {{marker}} 900000 2 28 flatpackstep flatpackbusy flatstagebacklog >
            900000 2 27 flatpackstep flatpackbusy >
            a c flatput flatstagecommit a draft flatput
            flatpackwait flatstagepacked flatstagebacklog flatstagepending a flatget >
            flatstagerollback flatstagebacklog a flatget >
            {{{p}}} flatstageopen flatstagebacklog flatstagepacked >
            900000 1 999 flatpackstep flatpackbusy >
            flatpacktick flatpackwait flatstagepacked flatstagebacklog >
            a d flatput flatstagecommit 0 9 999 flatpackstep flatpackbusy >
            flatpackwait flatstagepacked flatstagebacklog >
            a e flatput flatstagecommit flatstagepack flatstagebacklog >
            {{{p}}} flatstageopen flatstagepacked flatstagebacklog a flatget >"
        )),
        "\n 0 0\n marker 0 27\n 1\n 1 27 1 draft\n 27 c\n 27 1\n 1\n 2 0\n 1\n 3 0\n 0\n 4 0 e"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn scheduler_validates_limits_and_restarts_idle_time() {
    let p = path("idle");
    assert_eq!(
        stage(&format!(
            "std/flatpack.s. flatpacktick flaterror >
            {{{p}}} flatstagecreate a b flatput flatstagecommit
            1 0 1 flatpackstep flaterror >
            1 1 0 flatpackstep flaterror >
            -1 1 1 flatpackstep flaterror >
            1.5 1 1 flatpackstep flaterror >
            900000 2 100 flatpackstep flatpackbusy >
            _stchanged~ 899999 add _bgtime# _bgdue {{early}} {{wait}} if >
            _stchanged~ 900000 add _bgtime# _bgdue {{due}} {{late}} if >
            -1000000 _stchanged# a c flatput flatstagecommit
            900000 3 100 flatpackstep flatpackbusy >
            -1000000 _stchanged# flatpacktick flatpackbusy >
            flatpackwait flatstagepacked flatstagebacklog >"
        )),
        "\n no-stage\n invalid-pack-policy\n invalid-pack-policy\n invalid-pack-policy\n invalid-pack-policy\n 0\n wait\n due\n 0\n 1\n 2 0"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn replay_is_bounded_at_batch_boundaries_and_read_only_until_complete() {
    let p = path("steps");
    let src = include_str!("../../examples/flatsdb-replay.s").replace("archive.stage", &p);
    assert_eq!(run(&src), "\n 1 1 closed 74\n 2 2 open 29\n 3 1 open 0");
    let original = fs::read(&p).unwrap();
    assert_eq!(
        background(&format!(
            "{{{p}}} 0 flatstageopenstep flaterror >
             {{{p}}} 1 flatstageopenstep flatstageseq flatstageremaining >
             door bad flatput flaterror > door flatdel flaterror >
             flatstagecommit flaterror > flatpackstart flaterror flatpackbusy >
             flatstagepack flaterror > flatstagerollback flaterror >
             0 flatstageadvance flaterror > door flatget flatstagepending >
             2 flatstageadvance flatstageseq flatstageremaining flatcount >
             1 flatstageadvance door flatget >"
        )),
        "\n invalid-replay-budget\n 1 74\n replay-pending\n replay-pending\n replay-pending\n replay-pending 0\n replay-pending\n replay-pending\n invalid-replay-budget\n closed 0\n 3 0 1\n open"
    );
    assert_eq!(fs::read(&p).unwrap(), original);
    fs::remove_file(p).unwrap();
}

#[test]
fn corrupt_late_frame_rolls_back_the_entire_advance() {
    let p = path("step-corrupt");
    stage(&format!(
        "{{{p}}} flatstagecreate k first flatput flatstagecommit flatstagepack
         k second flatput flatstagecommit k flatdel flatstagecommit
         k final flatput flatstagecommit"
    ));
    let mut file = fs::read(&p).unwrap();
    *file.last_mut().unwrap() ^= 1;
    fs::write(&p, &file).unwrap();
    assert_eq!(
        stage(&format!(
            "{{{p}}} 1 flatstageopenstep flatstagepacked flatstageseq flatstageremaining >
             2 flatstageadvance flaterror flatstageseq flatstageremaining k flatget >
             1 flatstageadvance flatstageseq flatcount >
             1 flatstageadvance flaterror flatstageseq flatcount >"
        )),
        "\n 1 2 57\n invalid-stage 2 57 second\n 3 0\n invalid-stage 3 0"
    );
    assert_eq!(fs::read(&p).unwrap(), file);
    fs::remove_file(p).unwrap();
}

#[test]
fn refresh_verifies_prefix_and_resumes_a_pinned_suffix() {
    let p = path("refresh");
    stage(&format!(
        "{{{p}}} flatstagecreate k a flatput flatstagecommit flatstagepack
         k b flatput flatstagecommit k c flatput flatstagecommit"
    ));
    let file = fs::read(&p).unwrap();
    let cut = file.len() - 54;
    let hex = |bytes: &[u8]| bytes.iter().map(|b| format!("{b:02x}")).collect::<String>();
    fs::write(&p, &file[..cut]).unwrap();
    let suffix = hex(&file[cut..]);
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstageopen 1 flatstagerefresh flatstageseq >
             {{{p}}} {{~_stbase~}} {suffix} appendbytes drop
             1 flatstagerefresh flatstageseq flatstageremaining k flatget >
             {{{p}}} {{~_stbase~}} 00 appendbytes drop
             1 flatstageadvance flatstageseq flatstageremaining flatstagetail k flatget >
             1 flatstagerefresh flatstagetail flatstagebacklog >
             flatstagerepair k draft flatput 1 flatstagerefresh flaterror >
             flatstagerollback {{{p}}} {{~_stbase~}} 00 publishbytes drop
             1 flatstagerefresh flaterror flatstageseq k flatget >"
        )),
        "\n 1\n 2 27 b\n 3 0 0 c\n 1 54\n uncommitted-edits\n stage-replaced 3 c"
    );
    fs::remove_file(p).unwrap();
}

#[test]
fn worker_checkpoint_is_identical_to_synchronous_publication() {
    let p = path("worker-image");
    let q = path("owner-image");
    stage(&format!(
        "{{{p}}} flatstagecreate 00 00abff flatputb flatstagecommit flatstagepack
        door open flatput flatstagecommit"
    ));
    fs::copy(&p, &q).unwrap();
    assert_eq!(
        background(&format!(
            "{{{p}}} flatstageopen flatpackstart door locked flatput flatstagecommit
            flatpackwait flatstagepacked flatstageseq >
            {{{q}}} flatstageopen flatstagepack door locked flatput flatstagecommit
            flatstagepacked flatstageseq >"
        )),
        "\n 2 3\n 2 3"
    );
    assert_eq!(fs::read(&p).unwrap(), fs::read(&q).unwrap());
    fs::remove_file(p).unwrap();
    fs::remove_file(q).unwrap();
}

#[test]
fn rebuilt_search_keeps_terminal_and_inherited_output_order() {
    let src = "std/flatsearch.s. flatdbshared key abc flatput
        b flatpattern abcd flatpattern {} flatsearch flathit >
        ab flatpattern {} flatsearch flathit > flathit >
        abc flatpattern bc flatpattern {} flatsearch
        flathit > flathit > flathit > flathit > flathit flaterror >";
    assert_eq!(
        run(src),
        "\n key 0 1\n key 2 0\n key 0 1\n key 2 0\n key 0 1\n key 3 0\n key 4 1\n  0 0 end"
    );
}

#[test]
fn flatfind_sees_drafts_and_preserves_streaming_cursor() {
    let src = "std/flatsearch.s. flatdbshared
        a cat flatput aa cats flatput ab scatter flatput b cat flatput z dog flatput
        a cat flatfind >
        61 636174 flatfindb >
        {} {f} flatfindb flaterror >
        cat flatpattern {} flatsearch flathit >
        {} cat flatfind > flathit >
        aa dog flatput ab flatdel {} cat flatfind >
        {} {} flatfind >";
    assert_eq!(
        run(src),
        "\n a 0 aa 0 ab 1\n 61 0 6161 0 6162 1\n invalid-needle\n a 0 0\n a 0 aa 0 ab 1 b 0\n aa 0 0\n a 0 b 0\n a 0 aa 0 b 0 z 0"
    );
}

#[test]
fn row_matches_are_byte_aligned_and_commit_together() {
    let src = r"std/flatsearch.s. 61 62 a6162b 006162 {} bad rows \l
        rows 0 5 6162 offsets \byte_find_rows
        offsets spill >
        rows 0 6 62 offsets \byte_find_rows
        {accepted} {invalid} if > offsets spill >
        rows 1 3 62 rows \byte_find_rows rows spill >";
    assert_eq!(run(src), "\n -1 -1 -1 1 -1\n invalid\n -1 -1 -1 1 -1\n 0 -1");
}

#[test]
fn shared_routes_survive_divergence_rebuild_and_reset() {
    let stem = "ab00ff".repeat(48);
    let other = "ba00ff".repeat(48);
    // Include a nonadjacent branch, a shorter prefix, a duplicate with
    // different hex case and a miss after a previously terminal prefix.
    let pats = [
        format!("{stem}010203"), format!("{stem}010405"), other.clone(),
        format!("{stem}0102"), stem.to_uppercase(), String::new(),
        format!("{stem}010203").to_uppercase(), format!("{stem}010201"),
        format!("{other}ff"), "0203".into(),
    ];
    let text = format!("{stem}010203{stem}010405{other}ff{stem}010201");
    let mut src = format!("std/flatsearch.s. flatdbshared 01 {text} flatputb ");
    for (i, pat) in pats.iter().enumerate() {
        src.push_str(&format!("{{{pat}}} flatpatternb "));
        if i == 2 || i == 4 {
            src.push_str("{} flatsearchb flathitb drop drop drop ");
        }
    }
    src.push_str("{} flatsearchb {flathitb at@ id@ drop} {{~id~} {~at~} >} while flaterror > ");
    let mut expected = String::new();
    let mut ids: Vec<_> = (0..pats.len()).collect();
    ids.sort_by_key(|&id| std::cmp::Reverse(pats[id].len()));
    for end in (2..=text.len()).step_by(2) {
        for &id in &ids {
            let p = &pats[id];
            if !p.is_empty() && text[..end].ends_with(&p.to_lowercase()) {
                expected.push_str(&format!("\n {id} {}", (end - p.len()) / 2));
            }
        }
    }
    src.push_str(&format!("flatsearchnew {} flatpatternb {{}} flatsearchb flathitb >", pats[7]));
    expected.push_str(&format!("\n end\n 01 0 {}", (text.len() - pats[7].len()) / 2));
    assert_eq!(run(&src), expected);
}

#[test]
fn flatfindxor_keeps_prefix_order_and_the_active_cursor() {
    let src = "std/flatsearch.s. flatdbshared
        a cat flatput ab CAT flatput b cat flatput
        cat flatpattern {} flatsearch flathit >
        a cat flatfindxor > flathit >";
    assert_eq!(run(src), "\n a 0 0\n a 0 ab 0\n b 0 0");
}
