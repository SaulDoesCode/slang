use s3_core::rt::{Out, Program, Rt, Status};
use std::sync::{Arc, Mutex};

static PROGRAM: Program = Program::with_lib(s3_core::LIB);

fn check(src: &str, expected: &str) {
    let out = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&PROGRAM, Out::Buf(out.clone()));
    match rt.run_text(src) {
        Status::Done => {}
        Status::Error(e) => panic!("{e}"),
        _ => panic!("mixture did not finish"),
    }
    rt.flush();
    assert_eq!(out.lock().unwrap().as_slice(), expected.as_bytes());
    assert!(rt.args.is_empty() && rt.frames.is_empty());
}

#[test]
fn examples() {
    check(include_str!("../../examples/mixture.s"), "\n 6\n 5\n 6 5\n 5.5\n 5\n 1\n 3 6 9");
    check(include_str!("../../examples/mixture-wave.s"), "\n 2 1 0 -1 -2 -2 2 2\n 0 1 2 1 0 1 2 1");
}

#[test]
fn mixture_clone() {
    check(r#"std/mixture.s.
{0 gt} {2 mul} {2 add} {shape} mix
{shape} {other} clone {0 lt} {1 add} {1 sub} {shape} mix
3 {shape} decide 3 {other} decide >"#, "\n 2 6");
}

#[test]
fn mixture_effect() {
    check(r#"std/mixture.s.
0 calls#
{0 gt} {2 mul} {0 ( calls; ) 2 add} {m} mix
7 {m} decide calls~ >
7 {m} residue calls~ >
-7 {m} decide calls~ >"#, "\n 14 0\n 9 1\n -5 2");
}

#[test]
fn mixture_isolate() {
    check(r#"std/mixture.s.
9 origin#
{0 gt} {0 ( 99 origin# ) 2 mul} {origin~ add} {pair} mix
88 3 {pair} dualize origin~ >
88 3 {pair} {sub} according origin~ >"#, "\n 88 6 12 9\n 88 -6 9");
}

#[test]
fn mixture_inspect() {
    check(r#"std/mixture.s.
0 hits#
{hits;} {hits;} {hits;} {m} mix
{m} non hits~ >"#, "\n hits; hits; hits; 0");
}

#[test]
fn mixture_no_pred() {
    check(r#"std/mixture.s.
0 hits#
{0 ( hits; ) 0 gt} {inc} {dec} {pair} mix
7 {pair} dualize hits~ >
7 {pair} {0 lt} heresy hits~ >
7 {pair} decide hits~ >"#, "\n 8 6 0\n 6 0\n 8 1");
}

#[test]
fn mixture_metrics() {
    check(r#"std/mixture.s.
{0 gt} {2 mul} {2 add} {shape} mix
std/mixture.s.
-2 {shape} difference -2 {shape} discrepancy -2 {shape} coincide >"#, "\n -4 4 0");
}

#[test]
fn mixture_nested() {
    check(r#"std/mixture.s.
{0 gt} {2 mul} {2 add} {shape} mix
{0 gt} {{shape} decide} {neg} {second} mix 4 {second} dualize >"#, "\n 8 -4");
}

#[test]
fn missing_mixture_fails_before_eval() {
    let mut rt = Rt::new(&PROGRAM);
    match rt.run_text("std/mixture.s. 4 {missing} decide >") {
        Status::Error(e) => assert!(e.contains("invalid-mixture"), "{e}"),
        _ => panic!("missing mixture was accepted"),
    }
}
