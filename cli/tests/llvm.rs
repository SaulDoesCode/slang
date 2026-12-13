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
