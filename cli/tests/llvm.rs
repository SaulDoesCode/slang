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

#[test]
fn captured_operator_selects_named_kernels_outside_the_lane() {
    let src = include_str!("../../tools/llvm/lane-choice.s");
    let named = include_str!("../../tools/llvm/named-map.s");
    let (host, kernels) = s3_core::bend::build_llvm(src, "lane-choice.s").unwrap();
    let (_, reference) = s3_core::bend::build_llvm(named, "named-map.s").unwrap();
    assert_eq!(kernels.count, 2);
    assert!(kernels.skipped.is_empty());
    assert_eq!(kernels.ir, reference.ir);
    let main = host.split("fn s_main(").nth(1).unwrap();
    assert!(!main.contains("seq(") && !main.contains("lit!(\"*\")"));
    let native = s3_core::bend::build_rs(src, "lane-choice.s", None).unwrap();
    assert_eq!(native.matches("arithmetic_map(xs_,").count(), 2);
}

#[test]
fn numeric_capture_survives_and_local_choices_remain_per_element() {
    let src = include_str!("../../tools/llvm/lane-capture.s");
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-capture.s").unwrap();
    assert_eq!(kernels.count, 2);
    assert_eq!(kernels.ir.matches("double %a0)").count(), 2);
    assert!(!kernels.ir.contains("select i1"));
    let src = include_str!("../../tools/llvm/lane-local.s");
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-local.s").unwrap();
    assert_eq!(kernels.count, 1);
    assert!(kernels.ir.contains("fcmp oge") && kernels.ir.contains("select i1"));
}

#[test]
fn predicted_bodies_share_dependent_arithmetic_before_the_branch() {
    let src = include_str!("../../tools/llvm/shared-prefix.s");
    let host = s3_core::bend::build_rs(src, "shared-prefix.s", None).unwrap();
    let main = host.split("fn s_main(").nth(1).unwrap();
    let (before, after) = main.split_once(": f64 = if ").unwrap();
    for op in [" * (3.0f64)", " + (5.0f64)"] {
        assert_eq!(before.matches(op).count(), 1);
        assert!(!after.contains(op));
    }
    assert!(after.contains(" * (2.0f64)") && after.contains(" + (2.0f64)"));
}

#[test]
fn two_fixed_choices_match_four_named_kernels() {
    let src = include_str!("../../tools/llvm/lane-pair.s");
    let named = include_str!("../../tools/llvm/named-pair.s");
    let (_, reference) = s3_core::bend::build_llvm(named, "named-pair.s").unwrap();
    assert_eq!(reference.count, 4);
    // Either one interpolated sequence or two successive evals.
    let sequential = src.replace("=~ 3 ~second~", "=~} ~ {3 ~second~");
    assert_ne!(src, sequential);
    for program in [src, sequential.as_str()] {
        let (host, kernels) = s3_core::bend::build_llvm(program, "lane-pair.s").unwrap();
        assert_eq!(kernels.count, 4);
        assert!(kernels.skipped.is_empty());
        assert_eq!(kernels.ir, reference.ir);
        assert!(!host.split("fn s_main(").nth(1).unwrap().contains("seq("));
    }
}

#[test]
fn eight_choices_leave_one_unsplit_rust_map() {
    let src = include_str!("../../tools/llvm/lane-limit.s");
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-limit.s").unwrap();
    assert_eq!(kernels.count, 0);
    assert_eq!(kernels.skipped.len(), 1);
    assert!(kernels.ir.trim().is_empty());
}

#[test]
fn eight_paths_share_four_named_kernels() {
    let src = include_str!("../../tools/llvm/lane-alias.s");
    let named = include_str!("../../tools/llvm/named-pair.s");
    let (_, reference) = s3_core::bend::build_llvm(named, "named-pair.s").unwrap();
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-alias.s").unwrap();
    assert_eq!(kernels.count, 4);
    assert!(kernels.skipped.is_empty());
    assert_eq!(kernels.ir, reference.ir);
}

#[test]
fn overlapping_paths_and_repeated_guards_emit_only_distinct_loops() {
    for (src, count) in [
        (include_str!("../../tools/llvm/lane-overlap.s"), 3),
        (include_str!("../../tools/llvm/lane-repeated.s"), 2),
    ] {
        let (_, kernels) = s3_core::bend::build_llvm(src, "choices.s").unwrap();
        assert_eq!(kernels.count, count);
        assert!(kernels.skipped.is_empty());
        assert_eq!(kernels.ir.matches("fmul double").count(), 3);
        assert_eq!(kernels.ir.matches("fadd double").count(), 3);
    }
}

#[test]
fn fixed_coefficients_match_a_numeric_argument() {
    let src = include_str!("../../tools/llvm/lane-param.s");
    let named = include_str!("../../tools/llvm/named-param.s");
    let (_, reference) = s3_core::bend::build_llvm(named, "named-param.s").unwrap();
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-param.s").unwrap();
    assert_eq!(kernels.count, 1);
    assert!(kernels.skipped.is_empty());
    assert_eq!(kernels.ir, reference.ir);
    assert!(kernels.ir.contains("fmul double %v0, %a0"));

    let repeated = src.replace("{~gain~} ~", "{~gain~} ~ {~gain~} ~");
    let (_, twice) = s3_core::bend::build_llvm(&repeated, "twice.s").unwrap();
    assert_eq!(twice.count, 1);
    assert_eq!(twice.ir.matches("fmul double").count(), 2);
    assert!(!twice.ir.contains("%a1"));
}

#[test]
fn two_coefficients_leave_only_the_operator_choice() {
    let src = include_str!("../../tools/llvm/lane-affine.s");
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-affine.s").unwrap();
    assert_eq!(kernels.count, 2);
    assert!(kernels.skipped.is_empty());
    assert_eq!(kernels.ir.matches("fmul double %v0, %a0").count(), 2);
    assert_eq!(kernels.ir.matches("fadd double %v1, %a1").count(), 2);
    assert_eq!(kernels.ir.matches("0x402A000000000000").count(), 2);
}

#[test]
fn doubling_keeps_the_constant_for_strength_reduction() {
    let src = include_str!("../../tools/llvm/lane-double.s");
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-double.s").unwrap();
    assert_eq!(kernels.count, 2);
    assert!(kernels.ir.contains("fmul double %v0, 0x4000000000000000"));
    assert!(!kernels.ir.contains("%a0"));
}

#[test]
fn interpolated_numbers_match_scripts_and_numeric_captures() {
    let src = include_str!("../../tools/llvm/lane-word.s");
    let (_, reference) = s3_core::bend::build_llvm(
        include_str!("../../tools/llvm/named-param.s"),
        "named-param.s",
    )
    .unwrap();
    for program in [
        src,
        include_str!("../../tools/llvm/lane-param.s"),
        &src.replace("{5}", "{3.0000000000000004}"),
    ] {
        let (host, kernels) = s3_core::bend::build_llvm(program, "lane-word.s").unwrap();
        assert_eq!(kernels.count, 1);
        assert!(kernels.skipped.is_empty());
        assert_eq!(kernels.ir, reference.ir);
        assert!(!host.split("fn s_main(").nth(1).unwrap().contains("fmt("));
    }
    let twice = src.replace("{~gain~ * =~} ~", "{~gain~ * =~} ~ {~gain~ * =~} ~");
    let (_, kernels) = s3_core::bend::build_llvm(&twice, "twice.s").unwrap();
    assert_eq!(kernels.count, 1);
    assert_eq!(kernels.ir.matches("fmul double").count(), 2);
    assert!(!kernels.ir.contains("%a1"));
}

#[test]
fn mixed_text_and_numbers_keep_their_original_map() {
    let src = include_str!("../../tools/llvm/lane-word.s");
    for word in ["05", "oops", "-0", "3.0"] {
        let program = src.replace("{5}", &format!("{{{word}}}"));
        let (_, kernels) = s3_core::bend::build_llvm(&program, "mixed-word.s").unwrap();
        assert_eq!(kernels.count, 0, "{word}");
        assert_eq!(kernels.skipped.len(), 1);
    }
}

#[test]
fn numeric_word_choices_preserve_the_operator_and_host_tests() {
    let src = include_str!("../../tools/llvm/lane-words.s");
    let scripts = include_str!("../../tools/llvm/lane-affine.s");
    let (_, kernels) = s3_core::bend::build_llvm(src, "lane-words.s").unwrap();
    let (_, reference) = s3_core::bend::build_llvm(scripts, "lane-affine.s").unwrap();
    assert_eq!(kernels.count, 2);
    assert_eq!(kernels.ir, reference.ir);
}

#[test]
fn many_gains_share_one_numeric_loop() {
    let many = include_str!("../../tools/llvm/lane-word-many.s");
    let four = include_str!("../../tools/llvm/lane-word-four.s");
    let direct = include_str!("../../tools/llvm/named-param.s");
    let (_, reference) = s3_core::bend::build_llvm(direct, "named-param.s").unwrap();
    for src in [
        many,
        four,
        &many.replace("{7}", "{3.0000000000000004}"),
        &many.replace("{7}", "{-7}"),
    ] {
        let (host, kernels) = s3_core::bend::build_llvm(src, "many.s").unwrap();
        assert!(kernels.skipped.is_empty());
        assert_eq!(kernels.count, 1);
        assert_eq!(kernels.ir, reference.ir);
        assert!(!host.split("fn s_main(").nth(1).unwrap().contains("fmt("));
    }
    let repeated = four.replace("{~gain~ * =~} ~", "{~gain~ * =~} ~ {~gain~ * =~} ~");
    let (_, kernels) = s3_core::bend::build_llvm(&repeated, "repeat.s").unwrap();
    assert_eq!(kernels.count, 1);
    assert_eq!(kernels.ir.matches("fmul double").count(), 2);
    assert!(!kernels.ir.contains("%a1"));
}

#[test]
fn many_gains_preserve_special_constants_and_text() {
    let many = include_str!("../../tools/llvm/lane-word-many.s");
    for old in ["{3}", "{5}", "{7}"] {
        let (_, kernels) =
            s3_core::bend::build_llvm(&many.replace(old, "{2}"), "double.s").unwrap();
        assert_eq!(kernels.count, 2);
        let (_, kernels) = s3_core::bend::build_llvm(&many.replace(old, "{05}"), "text.s").unwrap();
        assert_eq!(kernels.count, 0);
        assert_eq!(kernels.skipped.len(), 1);
    }
}

#[test]
fn correlated_captures_and_unit_remainder() {
    let (ok, report, direct) = emit("tools/llvm/named-correlated.s", "direct-guards.ll");
    assert!(ok, "{report}");
    let (ok, report, nested) = emit("tools/llvm/lane-correlated.s", "lane-guards.ll");
    assert!(ok, "{report}");
    assert_eq!(nested, direct);
    assert_eq!(nested.matches("define void").count(), 2);
    let (ok, report, unit) = emit("tools/llvm/unit-rem.s", "unit-rem.ll");
    assert!(ok, "{report}");
    assert!(unit.contains("call double @llvm.trunc.f64"));
    assert!(unit.contains("call double @llvm.copysign.f64"));
    assert!(!unit.contains("frem double"));
}
