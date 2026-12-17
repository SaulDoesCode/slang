use s3_core::bend::build_wgsl;

#[test]
fn exports_one_lane_before_the_host() {
    let src = include_str!("../../examples/echo-ripple.s");
    let code = build_wgsl(src, "ripple.s").unwrap();
    assert!(code.contains("fn s3_lane(v0: f32, a0: f32) -> f32"));
    assert!(code.contains("arrayLength(&items)"));
    assert!(code.contains("select("));
    assert!(code.contains("params[0]"));
    assert!(!code.contains("define void"));
    let no_capture = build_wgsl(include_str!("../../examples/triangle.s"), "tone.s").unwrap();
    assert!(!no_capture.contains("binding(1)"));
    assert!(no_capture.contains(" % "));
}

#[test]
fn no_silent_partial_shader() {
    for (src, reason) in [
        ("3 4 + =~ >", "found 0"),
        (include_str!("../../tools/llvm/lane-double.s"), "found 2"),
        (
            include_str!("../../tools/llvm/lane-limit.s"),
            "unsupported WGSL maps",
        ),
    ] {
        let err = build_wgsl(src, "reject.s").unwrap_err();
        assert!(err.contains(reason), "{err}");
    }
}

#[test]
fn fragment_inputs_are_coordinates_then_uniforms() {
    use s3_core::bend::build_fragment;
    let src = include_str!("../../examples/echo-current.s");
    let (gpu, cpu) = build_fragment(src, "current.s").unwrap();
    assert!(gpu.contains("@vertex fn s3_vertex"));
    assert!(gpu.contains("@fragment fn s3_fragment"));
    assert!(gpu.contains(
        "s3_lane(floor(pos.x), floor(pos.y), params[0], params[1], params[2], params[3])"
    ));
    assert!(!gpu.contains("storage"));
    assert!(cpu.contains("export function s3Pixel"));
    assert!(cpu.contains("Math.fround"));
    assert!(build_wgsl(src, "current.s")
        .unwrap_err()
        .contains("four numeric"));
    let (flat, _) = build_fragment(include_str!("../../examples/triangle.s"), "flat.s").unwrap();
    assert!(!flat.contains("@binding"));
    assert!(flat.contains("s3_lane(floor(pos.x))"));
    assert!(build_fragment(include_str!("../../tools/llvm/lane-double.s"), "two.s").is_err());
}

#[test]
fn simulation_lanes_preserve_signed_results() {
    use s3_core::bend::build_lane_js;
    let code = build_lane_js(include_str!("../../examples/gloam-watch.s"), "watch.s").unwrap();
    assert!(code.starts_with("export function s3Lane(v0, a0, a1, a2, a3, a4)"));
    assert!(code.contains("0.076") && code.contains("(0.0) -"));
    assert!(!code.contains("fround") && !code.contains("Math.floor"));
    for src in ["3 4 + =~ >", include_str!("../../tools/llvm/lane-double.s")] {
        assert!(build_lane_js(src, "invalid.s").is_err());
    }
}
