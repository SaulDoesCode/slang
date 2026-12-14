// IR emission needs neither LLVM nor an external compiler.
use std::{fs, path::Path, process::Command};

fn emit(source: &str, file: &str) -> (bool, String, String) {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("llvm-tests");
    fs::create_dir_all(&dir).unwrap();
    let ll = dir.join(file);
    let _ = fs::remove_file(&ll);
    let out = Command::new(env!("CARGO_BIN_EXE_s3"))
        .current_dir(Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap())
        .args(["llvm", source, "-o"])
        .arg(&ll)
        .output()
        .unwrap();
    (
        out.status.success(),
        String::from_utf8(out.stderr).unwrap(),
        fs::read_to_string(ll).unwrap_or_default(),
    )
}

#[test]
fn specialised_map_uses_runtime_parameters_and_ordered_comparisons() {
    let (ok, report, ir) = emit("tools/llvm/captures.s", "capture.ll");
    assert!(ok, "{report}");
    for pattern in [
        "double %a0, double %a1",
        "fcmp ogt double",
        "select i1",
        "icmp eq i64 %n, 0",
        "store double",
    ] {
        assert!(ir.contains(pattern), "{ir}");
    }
    assert!(!ir.contains(" fast "));
}

#[test]
fn unsupported_map_stays_in_rust() {
    let (ok, report, ir) = emit("tools/llvm/mixed.s", "mix.ll");
    assert!(ok, "{report}");
    assert!(report.contains("unsupported numeric operation"), "{report}");
    assert_eq!(ir.matches("define void").count(), 1);
    assert!(ir.contains("fadd double %v0, 0x3FF4000000000000"), "{ir}");
}

#[test]
fn no_map_reports_failure_for_ir_only() {
    let (ok, report, ir) = emit("tools/llvm/kernel.s", "none.ll");
    assert!(
        !ok && report.contains("no eligible numeric maps") && ir.is_empty(),
        "{report}"
    );
}

#[test]
fn two_numeric_forks_fuse_into_one_load_and_store() {
    let (ok, report, ir) = emit("tools/llvm/fused.s", "fused.ll");
    assert!(ok, "{report}");
    assert_eq!(ir.matches("load double").count(), 1, "{ir}");
    assert_eq!(ir.matches("store double").count(), 1, "{ir}");
    assert!(
        ir.contains("fadd double") && ir.contains("fmul double"),
        "{ir}"
    );
}

#[test]
fn remainder_reuses_signed_zero_and_preserves_order_of_operations() {
    let (ok, report, ir) = emit("tools/llvm/edge.s", "rem.ll");
    assert!(ok, "{report}");
    assert!(ir.contains("frem double"), "{ir}");
    assert!(ir.contains("fsub double 0x8000000000000000"), "{ir}");
    assert!(ir.contains("fcmp olt double"), "{ir}");
    assert!(!ir.contains(" fast "), "{ir}");
}

#[test]
fn native_short_arithmetic_selects_ownership_at_runtime() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap();
    for (file, short) in [
        ("tools/parity/lanes.s", true),
        ("tools/parity/alias.s", true),
        ("core/tests/bend/lanes_rem.s", false),
        ("tools/llvm/captures.s", false),
    ] {
        let src = fs::read_to_string(root.join(file)).unwrap();
        let host = s3_core::bend::build_rs(&src, file, None).unwrap();
        assert_eq!(host.contains("arithmetic_map(xs_,"), short, "{file}");
    }
}

#[test]
fn only_independent_repetitions_are_batched() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap();
    for (file, batch) in [
        ("tools/parity/lanes.s", true),
        ("tools/parity/invariant.s", true),
        ("tools/parity/counter.s", false),
        ("tools/parity/dependent.s", false),
        ("tools/parity/observed.s", false),
        ("tools/parity/alias.s", false),
    ] {
        let src = fs::read_to_string(root.join(file)).unwrap();
        let host = s3_core::bend::build_rs(&src, file, None).unwrap();
        assert_eq!(host.contains("map_rounds(v"), batch, "{file}");
    }
}

#[test]
fn missing_stage_never_silently_uses_the_interpreter() {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("empty-compiler-stages");
    fs::create_dir_all(&dir).unwrap();
    let output = Command::new(env!("CARGO_BIN_EXE_s3"))
        .current_dir(Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap())
        .args(["llvm", "--stages"])
        .arg(&dir)
        .args(["tools/parity/lanes.s", "-o"])
        .arg(dir.join("missing.ll"))
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(2));
    assert!(String::from_utf8_lossy(&output.stderr).contains("missing compiled stage"));
    assert!(!dir.join("missing.ll").exists());
}

#[test]
fn nested_eval_selects_compiled_loops_before_entering_the_map() {
    let src = include_str!("../../tools/llvm/predict-map.s");
    let (host, kernels) = s3_core::bend::build_llvm(src, "predict-map.s").unwrap();
    assert_eq!(kernels.count, 2);
    assert!(kernels.skipped.is_empty());
    assert_eq!(kernels.ir.matches("fadd double").count(), 1);
    assert_eq!(kernels.ir.matches("fmul double").count(), 1);
    let main = host.split("fn s_main(").nth(1).unwrap();
    assert!(!main.contains("seq(") && !main.contains("lit!(\"*\")"));
    assert!(!main.contains("⟪xs"));
}

#[test]
fn repeated_holes_share_a_choice_and_large_products_decline() {
    let mut src = String::new();
    let mut holes = String::new();
    for i in 0..7 {
        src.push_str(&format!("{{a}} p{i}` {{{{b}} p{i}`}} set{i}$ argc~ {i} == set{i}.? //\n"));
        holes.push_str(&format!("~p{i}~ "));
    }
    let compile = |text: &str| s3_core::bend::build_rs(text, "choices.s", None);
    let repeated = format!("{src}{{{}}} ~ >", "~p0~ ".repeat(7));
    compile(&repeated).unwrap();
    let product = format!("{src}{{{holes}}} ~ >");
    assert!(compile(&product).unwrap_err().contains("too many predicted script combinations"));
    let unknown = "args 0 src [l] {~src~} ~";
    assert!(compile(unknown).unwrap_err().contains("finite set"));
}
