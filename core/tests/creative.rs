use s3_core::rt::{Out, Program, Rt, Status};
use std::sync::{Arc, Mutex};

fn run(src: &str) -> String {
    static P: Program = Program::with_lib(s3_core::LIB);
    let output = Arc::new(Mutex::new(Vec::new()));
    let mut rt = Rt::with_out(&P, Out::Buf(output.clone()));
    if let Status::Error(e) = rt.run_text(src) {
        panic!("{e}")
    }
    rt.flush();
    let bytes = output.lock().unwrap().clone();
    String::from_utf8(bytes).unwrap()
}

#[test]
fn creative_modules_compose() {
    assert_eq!(run(include_str!("../../examples/creative.s")), concat!(
        "\n 440 2 84000\n 0.375 1\n -1 5 2\n bcbcbc\n b28238",
        "\n 50360a3120310a3235350ab28238",
        "\n 524946462800000057415645666d7420100000000100020080bb000000ee02000400100064617461040000000080ff7f"
    ));
}

#[test]
fn color_roundtrips_and_field_edges() {
    let mut s = String::from("std/color.s. std/field.s. ");
    let mut expected = String::new();
    for i in 0..256 {
        s.push_str(&format!("sentinel {i} {} 1 rgblinear rgbbytes > ", 255 - i));
        expected.push_str(&format!("\n sentinel {i} {} 1", 255 - i));
    }
    assert_eq!(run(&s), expected);
    assert_eq!(
        run("std/field.s.
        3 4 0 0 0 0 1 sdcapsule 0 0 2 3 sdbox 1 2 sdcut >
        -1 0 sdcover 1 0 sdcover 0 1 sdcover 2 4 sdstroke >
        -2 -1 sdunion -2 -1 sdintersect >"),
        "\n 4 -2 1\n 1 0 0.5 0\n -2 -1"
    );
}

#[test]
fn musical_boundaries() {
    assert_eq!(
        run("std/music.s.
        1 0 48000 beatframe {bad} {failed} if >
        1 120 0 beatframe {bad} {failed} if >
        1 120 48000 beatframe {good} {bad} if >
        -1 2 0 0 0.5 0 adsr 0 2 0 0 0.5 0 adsr 2 2 0 0 0.5 0 adsr >
        3 2 1 2 0.5 2 adsr 4 2 1 2 0.5 2 adsr >
        -1 pangains 1 pangains 0 dbgain 57 notehz >"),
        "\n 0 failed\n 0 failed\n 24000 good\n 0 0.5 0\n 0.375 0\n 1 0 0 1 1 220"
    );
}

#[test]
fn media_requires_complete_pixels_and_frames() {
    assert_eq!(
        run("std/media.s. -2 pcm16 0 pcm16 0.5 pcm16 2 pcm16 >"),
        "\n 0080 0000 0040 ff7f"
    );
    for case in [
        "1 2 ff ppmbytes",
        "1 1 gg ppmbytes",
        "0 1 {} ppmbytes",
        "1.5 1 000000 ppmbytes",
        "0 2 00000000 wavbytes",
        "48000 2 0000 wavbytes",
        "44100 3 000000000000 wavbytes",
        "44100 1 zz wavbytes",
    ] {
        assert_eq!(
            run(&format!("std/media.s. 17 {case} {{bad}} {{rejected}} if >")),
            "\n 17 media-size-error rejected",
            "{case}"
        );
    }
}

#[test]
fn quaternion_frames_match_right_handed_rotations() {
    assert_eq!(run(include_str!("../../examples/hinge.s")), "\n 10 0 3\n 2 0 0\n 0 0 -1");
    let mut src = String::from("std/all.s. std/quat.s. ");
    let mut expected = vec![];
    for i in -40..=40 {
        let turns = i as f64 / 32.0;
        let (sin, cos) = (turns * std::f64::consts::TAU).sin_cos();
        src.push_str(&format!("7 1 0 0 0 0 3 {turns} qturn qrotate > "));
        expected.extend([7.0, cos, sin, 0.0]);
    }
    src.push_str("1 0 0 0 1 0 0.25 qturn 0 0 1 0.25 qturn qmul qrotate >
        qidentity 0 0 0 -1 0.5 qnlerp >
        0 0 0 0.25 qturn qidentity qdot >
        1 0 0 1 0 0 -1 0.00000001 0 qbetween qrotate >
        1 0 0 qidentity 0 0 1 0 0.5 qnlerp qrotate >
        0 0 0 1 0 0 qbetween >
        1 2 3 4 5 6 1 2 3 0.17 qturn qtransform 4 5 6 1 2 3 0.17 qturn quntransform >");
    expected.extend([0.,1.,0., 0.,0.,0.,1., 1., -1.,1e-8,0., 0.,1.,0., 0.,0.,0.,1., 1.,2.,3.]);
    let actual = run(&src);
    let values: Vec<f64> = actual.split_whitespace().map(|s| s.parse().unwrap()).collect();
    assert_eq!(values.len(), expected.len());
    for (i, (a, b)) in values.iter().zip(expected).enumerate() {
        assert!((a - b).abs() < 1e-10, "component {i}: {a} vs {b}");
    }
}

#[test]
fn seeded_fields_repeat_and_preserve_the_random_stream() {
    let out = run("std/noise.s. std/noise.s.
        123 seed rand > 123 seed
        -0.25 1.5 5 3 7 tilenoise 4.75 -1.5 5 3 7 tilenoise >
        -0.25 1.5 5 3 7 5 tilefbm 4.75 -1.5 5 3 7 5 tilefbm >
        -0.25 1.5 5 3 7 0.75 tilewarp 4.75 -1.5 5 3 7 0.75 tilewarp >
        -1 0 7 cellnoise -1 7 noise1 -1 0 7 noise2 -1 0 8 noise2 >
        0.25 1.5 5 3 7 1 tilefbm 0.25 1.5 5 3 7 tilenoise >
        rand >");
    let v: Vec<f64> = out.split_whitespace().map(|s| s.parse().unwrap()).collect();
    assert_eq!(v.len(), 16);
    assert_eq!(v[0], v[15]);
    assert_eq!(v[1], v[2]);
    assert_eq!(v[3], v[4]);
    assert!((v[7] - v[5] - 5.0).abs() < 1e-12);
    assert!((v[8] - v[6] + 3.0).abs() < 1e-12);
    assert_eq!(v[9], v[10]);
    assert_eq!(v[9], v[11]);
    assert_ne!(v[9], v[12]);
    assert_eq!(v[13], v[14]);
    assert_eq!(run("std/noise.s. tag 0 ridge 0.5 ridge 1 ridge >"), "\n tag 0 1 0");
}

#[test]
fn rhythms_rotate_and_scales_extend_below_root() {
    assert_eq!(
        run("std/sequence.s. 0 2 3 7 10 pent \\l
        tag -1 60 pent scalenote -6 60 pent scalenote 5 60 pent scalenote >
        2 60 missing scalenote {bad} {empty} if >
        -1 5 2 cyclestep 4 5 -1 cyclestep >
        1 0.5 0.25 swingbeat 2 0.5 0.25 swingbeat >
        {n~ 3 8 1 pulseat >} beat$ 8 beat &&&
        1 0 8 0 pulseat -1 8 8 0 pulseat >"),
        "\n tag 58 46 72\n 0 empty\n 3 1\n 0.625 1\n 0\n 1\n 0\n 0\n 1\n 0\n 0\n 1\n 0 1"
    );
}
