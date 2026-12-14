use s3_core::rt::{Out, Program, Rt, Status};
use std::sync::{Arc, Mutex};

static PROGRAM: Program = Program::with_lib(s3_core::LIB);

fn run(src: &str) -> String {
    let out = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&PROGRAM, Out::Buf(out.clone()));
    match rt.run_text(src) {
        Status::Done => {}
        Status::Error(e) => panic!("{e}"),
        _ => panic!("did not finish"),
    }
    let bytes = out.lock().unwrap().clone();
    String::from_utf8(bytes).unwrap()
}

#[test]
fn checks_are_values_and_the_chosen_arm_can_change_ow() {
    for (op, want) in [
        ("=", 0),
        ("!=", 1),
        ("==", 0),
        ("<<", 1),
        (">>", 0),
        ("<<=", 1),
        (">>=", 0),
    ] {
        let src = format!("1 1 == {{prefix}} 2 3 {{{op}}} check > {{unchanged}} >?");
        assert_eq!(run(&src), format!("\n prefix {want}\n unchanged"));
    }
    assert_eq!(
        run("1 1 == 1 {0 1 ==} {missing.} guard {changed} >!"),
        "\n changed"
    );
    assert_eq!(
        run("1 2 {<<} check flag# 2 1 << flag~ {7} {missing.} guard >"),
        "\n 7"
    );
}

#[test]
fn match_is_ordered_lazy_and_nestable() {
    assert_eq!(
        run("2 2 {3 3 {{hit}} {missing.} match} 2 {missing.} {missing.} match >"),
        "\n hit"
    );
    assert_eq!(run("{} {} {7} {missing.} match >"), "\n 7");
    assert_eq!(run("1 01 {missing.} {{fallback}} match >"), "\n fallback");
}

#[test]
fn proxy_binding_uses_the_callers_line_and_can_be_replaced() {
    assert_eq!(
        run("{raw|} {raw@} p proxy 7 8 p.set.. p.get.. > {9} {raw@} p proxy p.get.. >"),
        "\n 7 8\n 9"
    );
    assert_eq!(
        run("{raw|} {raw@} p proxy {red blue} p.set.. p.get.. >"),
        "\n red blue"
    );
}

#[test]
fn malformed_forms_fail_before_running_a_body() {
    for src in [
        "1 {} guard",
        "1 1 {&} check",
        "0 {yes} {no} match",
        "{} {} {} proxy",
        "{} p proxy",
    ] {
        let mut rt = Rt::with_out(&PROGRAM, Out::Buf(Default::default()));
        assert!(matches!(rt.run_text(src), Status::Error(_)), "{src}");
    }
}

#[test]
fn control_and_accessors_lower_to_one_numeric_loop() {
    let src = include_str!("../../tools/llvm/control.s");
    let (_, k) = s3_core::bend::build_llvm(src, "control.s").unwrap();
    assert_eq!(k.count, 1);
    assert!(k.skipped.is_empty());
    assert_eq!(k.ir.matches("fcmp ").count(), 1);
    assert_eq!(k.ir.matches("select i1").count(), 1);
    assert!(!k.ir.contains("call "));
}
