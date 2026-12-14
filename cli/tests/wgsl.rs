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
