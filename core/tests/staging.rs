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
                "{{{p}}} flatstageopen flatstageseq flatstagetail k flatget flatcount >"
            )),
            format!("\n 1 {} old 1", cut - prefix.len()),
            "cut {cut}"
        );
        assert_eq!(fs::read(&p).unwrap(), &all[..cut]);
    }
    assert_eq!(
        stage(&format!(
            "{{{p}}} flatstageopen k fixed flatput flatstagecommit flaterror >
        flatstagerepair flatstagetail > flatstagecommit flatstageseq >
        {{{p}}} flatstageopen k flatget flatcount >"
        )),
        "\n repair-tail\n 0\n 2\n fixed 1"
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
