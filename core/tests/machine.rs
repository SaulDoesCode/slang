use s3_core::rt::*;
use std::sync::{Arc, Mutex};

static P: Program = Program::with_lib(s3_core::LIB);

fn rt() -> (Rt, Arc<Mutex<Vec<u8>>>) {
    let buf = Arc::new(Mutex::new(Vec::new()));
    (Rt::with_out(&P, Out::Buf(buf.clone())), buf)
}

fn text(b: &Arc<Mutex<Vec<u8>>>) -> String {
    String::from_utf8(b.lock().unwrap().clone()).unwrap()
}

#[test]
fn budget_steps_one_op_at_a_time() {
    let (mut r, out) = rt();
    r.run_src("1 2 + =~ > {3 4 + =~ >} f$ f.");
    let mut steps = 0;
    loop {
        match r.run(1) {
            Status::Ran => steps += 1,
            Status::Done => break,
            _ => panic!("unexpected status"),
        }
    }
    assert_eq!(text(&out), "\n 3\n 7");
    assert!(steps >= 10, "steps {}", steps);
}

#[test]
fn errors_end_the_run_with_a_status() {
    let (mut r, _) = rt();
    r.run_src("1 x# {nope.} f$ f.");
    match r.run(u64::MAX) {
        Status::Error(e) => assert!(e.contains("no script or file named 'nope'"), "{}", e),
        _ => panic!("expected an error"),
    }
    assert!(r.fs.is_empty());
    match r.run_text("x~ >") {
        Status::Done => {}
        _ => panic!("machine should be usable after an error"),
    }
}

#[test]
fn exit_is_a_status() {
    let (mut r, _) = rt();
    match r.run_text("7 <--") {
        Status::Exit(7) => {}
        _ => panic!("expected exit 7"),
    }
}

#[test]
fn breakpoints_stop_before_the_op() {
    let (mut r, out) = rt();
    r.unit_ids.insert("1 > 2 > 3 >".to_string(), 5);
    r.run_src("1 > 2 > 3 >");
    r.breaks.insert((5u64 << 32) | 2);
    assert!(matches!(r.run(u64::MAX), Status::Break));
    assert_eq!(text(&out), "\n 1");
    assert!(matches!(r.run(u64::MAX), Status::Done));
    assert_eq!(text(&out), "\n 1\n 2\n 3");
}

#[test]
fn deep_non_tail_recursion_uses_no_host_stack() {
    let (mut r, out) = rt();
    let st = r.run_text("0 c# {c; c~ 300000 << down.? 1 c:} down$ down. c~ >");
    assert!(matches!(st, Status::Done));
    assert_eq!(text(&out), "\n 0");
}

#[test]
fn eval_transitions_recheck_the_target_and_read_live_state() {
    let (mut r, out) = rt();
    let a = Val::of("x; x~ >".into());
    let b = Val::of("x: x~ >".into());
    assert!(matches!(r.run_text("9 x#"), Status::Done));
    let mut eval = |v| {
        r.args.push(v);
        r.cmd(Cmd::Eval);
        assert!(matches!(r.run(u64::MAX), Status::Done));
    };
    // Learn A -> B -> A, then violate both predictions.
    for v in [&a, &b, &a, &b, &a, &a, &b, &b] {
        eval(v.clone());
    }
    for i in 0..12 {
        eval(Val::of(format!("{} x#", i)));
    }
    eval(a);
    eval(b);
    assert_eq!(text(&out), "\n 10\n 9\n 10\n 9\n 10\n 11\n 10\n 9\n 12\n 11");
}

#[test]
fn predicted_eval_keeps_breakpoints_and_redefinition() {
    let (mut r, out) = rt();
    let body = Val::of("f.".into());
    r.unit_ids.insert("f.".into(), 8);
    for i in 1..=2 {
        assert!(matches!(r.run_text(&format!("{{{} >}} f$", i)), Status::Done));
        r.args.push(body.clone());
        r.cmd(Cmd::Eval);
        r.breaks.insert(8u64 << 32);
        assert!(matches!(r.run(u64::MAX), Status::Break));
        assert!(matches!(r.run(u64::MAX), Status::Done));
    }
    assert_eq!(text(&out), "\n 1\n 2");
}

#[test]
fn matching_key_and_value_share_bytes_without_sharing_mutations() {
    let (mut r, _) = rt();
    assert!(matches!(r.run_text("std/flats.s. {shared material description} {shared material description} flatput"), Status::Done));
    let keys = r.it.sym("_fkeys").0 as usize;
    let values = r.it.sym("_fvalues").0 as usize;
    let entry = |r: &Rt, i: usize| match r.lists[i].as_ref().unwrap().get(0).unwrap() {
        Val::R(s) => s,
        _ => panic!("expected owned string"),
    };
    let key = entry(&r, keys);
    assert!(std::rc::Rc::ptr_eq(&key, &entry(&r, values)));
    assert!(matches!(r.run_text("{shared material description} {a different material description} flatput"), Status::Done));
    assert_eq!(entry(&r, keys), key);
    assert_ne!(entry(&r, values), key);
}
