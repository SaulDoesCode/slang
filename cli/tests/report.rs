use s3_core::json::J;
use std::{fs, path::PathBuf, process::Command};

fn work(name: &str) -> PathBuf {
    let dir = PathBuf::from(env!("CARGO_TARGET_TMPDIR")).join(name);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn cli() -> Command {
    Command::new(env!("CARGO_BIN_EXE_s3"))
}

fn report(command: &mut Command, accepted: bool) -> J {
    let result = command.arg("--report").output().unwrap();
    let stderr = String::from_utf8_lossy(&result.stderr);
    assert_eq!(
        result.status.code(),
        Some(if accepted { 0 } else { 2 }),
        "{stderr}"
    );
    let json = J::strict(std::str::from_utf8(&result.stdout).unwrap()).unwrap();
    assert_eq!(json.get("schema").s(""), "s3.backend.v1");
    assert_eq!(json.get("accepted"), &J::Bool(accepted));
    json
}

#[test]
fn strict_mixed_build_preserves_outputs_and_reports_both_sites() {
    let dir = work("mixed");
    let file = "mixed λ.s";
    let src = include_str!("../../tools/llvm/mixed.s");
    fs::write(dir.join(file), src).unwrap();
    for path in ["out", "out.rs", "out.ll", "out.o"] {
        fs::write(dir.join(path), "keep").unwrap();
    }
    let r = report(
        cli()
            .current_dir(&dir)
            .args(["llvm", "--strict", file, "--keep", "-o", "out"]),
        false,
    );
    for path in ["out", "out.rs", "out.ll", "out.o"] {
        assert_eq!(fs::read_to_string(dir.join(path)).unwrap(), "keep");
    }
    assert_eq!(r.get("mode").s(""), "mixed");
    assert_eq!(r.get("source").s(""), file);
    assert_eq!(r.get("llvm_kernels").u(0), 1);
    assert_eq!(r.get("rust_kernels").u(0), 1);
    let maps = r.get("maps").arr();
    assert_eq!(maps.len(), 2);
    for site in maps {
        let pos = site.get("position");
        let at = pos.get("offset").u(u32::MAX);
        assert_eq!(src.chars().nth(at as usize), Some('⟪'));
        assert_eq!(pos.get("column").u(0), 1);
        if site.get("backend").s("") == "llvm" {
            assert_eq!(pos.get("line").u(0), 3);
            assert!(site.get("fallback").is_null());
        } else {
            assert_eq!(pos.get("line").u(0), 4);
            assert!(site
                .get("fallback")
                .s("")
                .contains("unsupported numeric operation"));
        }
    }
}

#[test]
fn native_fallback_is_explicit_and_optional() {
    let dir = work("fallback");
    fs::write(dir.join("eval.s"), "<_ _~ ~").unwrap();
    let out = dir.join("out.rs");
    fs::write(&out, "keep").unwrap();
    let rejected = report(
        cli()
            .current_dir(&dir)
            .args(["native", "eval.s", "--strict", "-o", "out.rs"]),
        false,
    );
    assert_eq!(fs::read_to_string(&out).unwrap(), "keep");
    let accepted = report(
        cli()
            .current_dir(&dir)
            .args(["native", "eval.s", "-o", "out.rs"]),
        true,
    );
    assert_eq!(accepted.get("mode").s(""), "machine");
    assert_eq!(accepted.get("reason"), rejected.get("reason"));
    assert!(accepted.get("reason").s("").contains("line 1"));
    assert!(accepted
        .get("dependencies")
        .arr()
        .iter()
        .any(|x| x.s("") == "embedded_machine"));
    assert_ne!(fs::read_to_string(out).unwrap(), "keep");
    let failed = report(
        cli()
            .current_dir(&dir)
            .args(["llvm", "eval.s", "-o", "out.ll"]),
        false,
    );
    assert_eq!(failed.get("mode").s(""), "unavailable");
}

#[test]
fn strict_llvm_requires_at_least_one_kernel_and_counts_after_fusion() {
    let dir = work("fusion");
    fs::write(dir.join("scalar.s"), "1 >").unwrap();
    let rejected = report(
        cli()
            .current_dir(&dir)
            .args(["llvm", "--strict", "scalar.s", "-o", "unused"]),
        false,
    );
    assert!(rejected.get("maps").arr().is_empty());
    assert!(!dir.join("unused").exists());
    fs::write(dir.join("fork.s"), include_str!("../../tools/llvm/fused.s")).unwrap();
    let r = report(
        cli()
            .current_dir(&dir)
            .args(["llvm", "fork.s", "-o", "out.ll", "--strict"]),
        true,
    );
    assert_eq!(r.get("mode").s(""), "llvm");
    assert_eq!(r.get("fusions").u(0), 1);
    assert_eq!(r.get("maps").arr().len(), 1);
    let plain = cli()
        .current_dir(&dir)
        .args(["llvm", "fork.s", "-o", "plain.ll"])
        .output()
        .unwrap();
    assert!(plain.status.success() && plain.stdout.is_empty());
    assert_eq!(
        fs::read(dir.join("out.ll")).unwrap(),
        fs::read(dir.join("plain.ll")).unwrap()
    );
}

#[test]
fn strict_native_rebuild_cannot_switch_to_the_machine() {
    let dir = work("rebuild");
    let path = dir.join("change.s");
    let bin = dir.join(format!("change{}", std::env::consts::EXE_SUFFIX));
    fs::write(&path, "42 >").unwrap();
    let r = report(
        cli()
            .args(["native", "--strict"])
            .arg(&path)
            .arg("-o")
            .arg(&bin),
        true,
    );
    assert_eq!(r.get("mode").s(""), "native");
    assert_eq!(Command::new(&bin).output().unwrap().stdout, b"\n 42");
    fs::write(path, "<_ _~ ~").unwrap();
    let result = Command::new(&bin)
        .env_remove("S3_REBUILT")
        .output()
        .unwrap();
    assert_eq!(result.status.code(), Some(2));
    assert!(result.stdout.is_empty());
    assert!(String::from_utf8_lossy(&result.stderr).contains("finite set"));
}

#[test]
fn strict_native_predicts_scripts_above_a_runtime_sized_line() {
    let dir = work("known-suffix");
    let path = dir.join("suffix.s");
    let bin = dir.join(format!("suffix{}", std::env::consts::EXE_SUFFIX));
    fs::write(
        &path,
        r"a b c argc~ \( {ok} \~ argc~ 2 {==} check {yes} {no} guard > \) >",
    )
    .unwrap();
    let r = report(
        cli()
            .args(["native", "--strict"])
            .arg(&path)
            .arg("-o")
            .arg(&bin),
        true,
    );
    assert_eq!(r.get("mode").s(""), "native");
    assert_eq!(
        Command::new(&bin).args(["x", "y"]).output().unwrap().stdout,
        b"\n b c ok yes\n a"
    );
    assert_eq!(
        Command::new(&bin).arg("x").output().unwrap().stdout,
        b"\n c ok no\n a b"
    );
}

#[test]
fn strict_negation_discards_the_dynamic_line_only() {
    let dir = work("runtime-negation");
    let path = dir.join("negate.s");
    let bin = dir.join(format!("negate{}", std::env::consts::EXE_SUFFIX));
    fs::write(&path, r"a b c argc~ \( 0 \( argc~ 2 == \) \!! {different} >? // {same} >! // \) >").unwrap();
    report(cli().args(["native", "--strict"]).arg(&path).arg("-o").arg(&bin), true);
    for n in 0..=3 {
        let args = vec!["x"; n];
        let expected = cli().arg("run").arg(&path).args(&args).output().unwrap();
        let got = Command::new(&bin).args(&args).output().unwrap();
        assert!(got.status.success() && expected.status.success());
        assert_eq!(got.stdout, expected.stdout);
    }
}

#[test]
fn strict_native_round_trips_variable_record_lengths() {
    let dir = work("var14");
    let path = dir.join("length.s");
    let bin = dir.join(format!("length{}", std::env::consts::EXE_SUFFIX));
    fs::write(&path, "std/bytes.s. argc~ var14 dup unvar14 >").unwrap();
    let r = report(
        cli()
            .args(["native", "--strict"])
            .arg(&path)
            .arg("-o")
            .arg(&bin),
        true,
    );
    assert_eq!(r.get("mode").s(""), "native");
    for (n, expected) in [(0, "\n 00 0"), (127, "\n 7f 127"), (128, "\n 8001 128")] {
        assert_eq!(
            Command::new(&bin)
                .args(vec!["x"; n])
                .output()
                .unwrap()
                .stdout,
            expected.as_bytes()
        );
    }
}
