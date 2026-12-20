// Folding: a program built with what it does before it reaches outside done at build time
// prints the same, ends the same, and reads input the same as the machine running it.
use s3_core::rt::*;
use std::collections::VecDeque;
use std::io::Write;
use std::sync::{Arc, Mutex};

static P: Program = Program::with_lib(s3_core::LIB);

/// stdout, the error line, and the exit code of the machine running src.
fn machine(src: &str, args: &[&str], stdin: &str) -> (String, String, i32) {
    let buf = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&P, Out::Buf(buf.clone()));
    rt.set_argv(args.iter().map(|a| a.to_string()).collect());
    rt.input = Some(stdin.lines().map(|l| l.to_string()).collect::<VecDeque<_>>());
    let st = rt.run_text(src);
    rt.flush();
    let out = String::from_utf8_lossy(&buf.lock().unwrap()).into_owned();
    match st {
        Status::Error(e) => (out, format!("s: {}", e), 1),
        Status::Exit(c) => (out, String::new(), c),
        _ => (out, String::new(), 0),
    }
}

fn build(src: &str, fold: bool, tag: &str) -> (std::path::PathBuf, String) {
    let exe = std::env::current_exe().unwrap();
    let (rlib, deps) = s3_core::compile::rlib_near(&exe).expect("libs3_core.rlib");
    let (rs, note) = s3_core::compile::compile_linked_with(("fold.s", src), &[], s3_core::LIB, None, fold).unwrap();
    let dir = std::env::temp_dir().join(format!("s3-fold-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let rsp = dir.join(format!("{}.rs", tag));
    std::fs::write(&rsp, &rs).unwrap();
    let bin = dir.join(tag);
    let o = std::process::Command::new("rustc")
        .args(["-O", "--edition", "2021", "-o"])
        .arg(&bin)
        .arg(&rsp)
        .args(s3_core::compile::link_args(&rlib, &deps))
        .output()
        .unwrap();
    assert!(o.status.success(), "{}", String::from_utf8_lossy(&o.stderr));
    (bin, note)
}

fn binary(bin: &std::path::Path, args: &[&str], stdin: &str) -> (String, String, i32) {
    let mut c = std::process::Command::new(bin).args(args).stdin(std::process::Stdio::piped()).stdout(std::process::Stdio::piped()).stderr(std::process::Stdio::piped()).spawn().unwrap();
    c.stdin.take().unwrap().write_all(stdin.as_bytes()).unwrap();
    let o = c.wait_with_output().unwrap();
    let err = String::from_utf8_lossy(&o.stderr).lines().find(|l| l.starts_with("s: ")).unwrap_or("").to_string();
    (String::from_utf8_lossy(&o.stdout).into_owned(), err, o.status.code().unwrap_or(-1))
}

/// (program, args, stdin, what folding does: "whole", "line", or "none")
const CASES: &[(&str, &[&str], &str, &str)] = &[
    ("std/core.s. {2 * =~} double$ 0 i# {i~ ys l i;} step$ 10 step &&& ys o l/ o~ > 21 double.. >", &[], "", "whole"),
    ("std/core.s. {2 * =~} double$ 5 x# {a} >\nargs 0 a [l] a~ > x~ double.. >", &["hi"], "", "line"),
    ("{1 2 3} xs /l xs o l/ o~ >\n<_ _~ > xs #l =~ >", &[], "line one\n", "line"),
    ("{3 + =~} 'add3' >< 4 add3 >\n<_ _~ add3 >", &[], "5\n", "line"),
    ("{a} >\n{<_ _~ >} {caught} try >\n{b} >", &[], "x\n", "line"),
    ("1 >\nnope.", &[], "", "whole"),
    ("1 > 3 <--", &[], "", "whole"),
    ("⟪1¦2¦3⟫ 10 * =~ ⨝ collect >\n<_ _~ >", &[], "z\n", "line"),
    ("⟪1¦2⟫ x# ⨝\n<_ _~ > collect >", &[], "z\n", "none"),
    ("⟪{echo a} < r~ >¦{echo b} < r~ >⟫ ⨝", &[], "", "none"),
    ("{n~ big l} fill$ 100000 fill &&&\n<_ _~ > big #l =~ >", &[], "q\n", "line"),
    ("1 2 1 ( 7 x# )\n<_ _~ x~ >", &[], "w\n", "line"),
    ("{:a@ :a~ :a~ * =~} sq$ 6 sq.. y#\n7 #prng y~ >", &[], "", "line"),
];

#[test]
fn folded_programs_do_what_the_machine_does() {
    for (i, (src, args, stdin, kind)) in CASES.iter().enumerate() {
        let want = machine(src, args, stdin);
        let (b0, n0) = build(src, false, &format!("u{}", i));
        let (b1, n1) = build(src, true, &format!("f{}", i));
        assert_eq!(n0, "");
        let got_kind = if n1.starts_with("folded whole") { "whole" } else if n1.starts_with("folded to line") { "line" } else { "none" };
        assert_eq!(got_kind, *kind, "case {}: {} ({})", i, src, n1);
        assert_eq!(binary(&b0, args, stdin), want, "case {} unfolded: {}", i, src);
        assert_eq!(binary(&b1, args, stdin), want, "case {} folded: {} ({})", i, src, n1);
    }
}

#[test]
fn blodra_folds_whole() {
    let here = env!("CARGO_MANIFEST_DIR");
    let src = format!("{}\n{}", std::fs::read_to_string(format!("{}/../examples/blodra.s", here)).unwrap(), std::fs::read_to_string(format!("{}/tests/blodra.walks", here)).unwrap());
    let want = machine(&src, &[], "");
    let (b, note) = build(&src, true, "blodra");
    assert!(note.starts_with("folded whole"), "{}", note);
    assert_eq!(binary(&b, &[], ""), want);
}

#[test]
fn literal_arithmetic_resumes_after_each_read() {
    let src = "<_ _~ > 6 7 * =~ 2 + =~ > <_ _~ > 8 4 / =~ 3 * =~ >";
    let emit = |enabled| s3_core::compile::compile_linked_with(
        ("resume.s", src), &[], s3_core::LIB, None, enabled
    ).unwrap().0;
    let generated = emit(true);
    assert!(generated.contains("rt.nset(S_EQ, 44.0)"));
    assert!(generated.contains("rt.nset(S_EQ, 6.0)"));
    assert!(!emit(false).contains("folded literal chain"));
    for (i, code) in [
        src,
        "<_ _~ > {9} '7' >< 6 7 * =~ 2 + =~ >",
        "<_ _~ > {9} '42' >< 6 7 * =~ 2 + =~ >",
        "<_ _~ > {9} =@ 6 7 * =~ 2 + =~ >",
        "<_ _~ 6 7 * =~ 2 + =~ >",
        "<_ _~ > {6 7 * =~ 2 + =~ >} again$ again. again.",
    ].iter().enumerate() {
        let input = "11\n13\n";
        let (bin, _) = build(code, true, &format!("resumed{i}"));
        assert_eq!(binary(&bin, &[], input), machine(code, &[], input), "{code}");
    }
}

#[test]
fn system_queries_are_never_baked_into_the_binary() {
    let (bin, note) = build("std/sys.s. processid > 6 7 * =~ 2 + =~ >", true, "livepid");
    assert!(!note.starts_with("folded whole"));
    let p = std::process::Command::new(bin).stdout(std::process::Stdio::piped()).spawn().unwrap();
    let pid = p.id();
    let out = p.wait_with_output().unwrap();
    assert!(out.status.success());
    assert_eq!(String::from_utf8(out.stdout).unwrap(),format!("\n {pid}\n 44"));
}

#[test]
fn sys_file_and_stream_words_preserve_the_line() {
    let dir = std::path::Path::new(env!("CARGO_TARGET_TMPDIR")).join(format!("sys-{}", std::process::id()));
    std::fs::create_dir_all(&dir).unwrap();
    let a = dir.join("a").display().to_string();
    let b = dir.join("b").display().to_string();
    let src = format!("std/sys.s. sentinel {{{a}}} sysread sysstore {{{a}}} {{456}} sysappend {{{a}}} {{{b}}} sysmove {{{b}}} sysload syswrite > 17 sysexit");
    let (bin, _) = build(&src, true, "sysfile");
    assert!(!dir.join("a").exists() && !dir.join("b").exists());
    assert_eq!(binary(&bin, &[], "123\n"), ("123456\n sentinel".into(), String::new(), 17));
    std::fs::remove_dir_all(dir).unwrap();
}

#[test]
fn shared_literal_tables_have_one_native_initializer() {
    let src = "{opal onyx agate garnet} stones /l
        stones argc~ first [l] {~first~} >
        3 argc~ - =~ idx# stones idx~ second [l] {~second~} >";
    let host = s3_core::bend::build_rs(src, "stones.s", None).unwrap();
    assert_eq!(host.matches("opal").count(), 1);
    assert_eq!(host.matches("garnet").count(), 1);
}

#[test]
fn single_substitution_keeps_literal_data_and_validates_new_buffers() {
    let src = "src <_ {~src~} 0 1 first byte_slice first~ >
        {~src~} 2047 1 last byte_slice last~ >
        {~src~} 2048 1 beyond byte_slice beyond~ >
        src <_ {~src~} 0 1 bad byte_slice bad~ >
        src <_ {~src~} > {before ~src~ after} >";
    let prefix = "aB".repeat(2047);
    let input = format!("{prefix}CD\n{prefix}XZ\n1 2 + =~ >\n");
    let expected = machine(src, &[], &input);
    assert_eq!(expected.0, "\n ab\n cd\n slice out of bounds\n invalid hex\n 1 2 + =~ >\n before 1 2 + =~ > after");
    assert_eq!(expected.2, 0);
    let (bin, _) = build(src, true, "substitution");
    assert_eq!(binary(&bin, &[], &input), expected);
}
