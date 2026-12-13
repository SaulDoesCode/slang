// The pixel words: the canvas's rules, and the same files from the machine, s3 native and s3 bend.
use s3_core::pix::Canvas;
use std::process::Command;

fn s3() -> String {
    format!("{}/../target/release/s3", env!("CARGO_MANIFEST_DIR"))
}

#[test]
fn colour_values_are_1_to_256() {
    let mut c = Canvas::new();
    c.size(2.0, 1.0).unwrap();
    c.set(0.0, 0.0, 1.0, 256.0, 128.9);
    assert_eq!(&c.px[0..3], &[0, 255, 127]);
    c.set(1.0, 0.0, 0.0, 300.0, f64::NAN);
    assert_eq!(&c.px[3..6], &[0, 255, 0]);
    assert_eq!(c.get(0.0, 0.0), [1.0, 256.0, 128.0]);
    assert_eq!(c.get(5.0, 0.0), [1.0, 1.0, 1.0]);
}

#[test]
fn writes_off_the_canvas_do_nothing_and_a_new_size_keeps_what_fits() {
    let mut c = Canvas::new();
    c.size(3.0, 2.0).unwrap();
    c.set(-1.0, 0.0, 9.0, 9.0, 9.0);
    c.set(3.0, 0.0, 9.0, 9.0, 9.0);
    c.set(0.0, 2.0, 9.0, 9.0, 9.0);
    assert!(c.px.iter().all(|&b| b == 0));
    c.rect(-5.0, -5.0, 7.0, 6.0, 2.0, 3.0, 4.0);
    assert_eq!(&c.px[0..6], &[1, 2, 3, 1, 2, 3]);
    assert_eq!(&c.px[6..9], &[0, 0, 0]);
    c.size(2.0, 3.0).unwrap();
    assert_eq!(&c.px[0..6], &[1, 2, 3, 1, 2, 3]);
    assert!(c.px[6..].iter().all(|&b| b == 0));
    assert!(c.size(65535.0, 65535.0).is_err());
}

#[test]
fn an_image_from_lists_and_a_short_list() {
    let mut c = Canvas::new();
    c.size(2.0, 1.0).unwrap();
    c.fill(10.0, 10.0, 10.0);
    c.image(&[5.0, 6.0], &[7.0], &[]);
    assert_eq!(c.px, vec![4, 6, 9, 5, 9, 9]);
}

fn run(dir: &std::path::Path, args: &[&str]) {
    let st = Command::new(args[0]).args(&args[1..]).current_dir(dir).status().unwrap();
    assert!(st.success(), "{:?}", args);
}

#[test]
fn the_machine_s3_native_and_s3_bend_write_the_same_files() {
    if !std::path::Path::new(&s3()).exists() {
        eprintln!("skipped: needs a release build of s3");
        return;
    }
    let here = env!("CARGO_MANIFEST_DIR");
    let progs = [("tests/pix/words.s", vec!["words.png", "words.bmp", "small.png"]), ("../examples/pixels.s", vec!["pixels.png"]), ("../examples/live.s", vec!["live.png"])];
    let bend = Command::new(std::env::var("S3_BEND").unwrap_or_else(|_| "bend".into())).arg("--version").output().is_ok();
    for (p, files) in progs {
        let name = std::path::Path::new(p).file_stem().unwrap().to_str().unwrap().to_string();
        let mut got: Vec<Vec<Vec<u8>>> = Vec::new();
        let mut ways = vec!["run", "native"];
        if bend {
            ways.push("bend");
        }
        for way in &ways {
            let dir = std::env::temp_dir().join(format!("s3-pix-{}-{}", name, way));
            let _ = std::fs::remove_dir_all(&dir);
            std::fs::create_dir_all(&dir).unwrap();
            let src = dir.join(format!("{}.s", name));
            std::fs::copy(format!("{}/{}", here, p), &src).unwrap();
            let s = src.to_str().unwrap();
            if *way == "run" {
                run(&dir, &[&s3(), "run", s]);
            } else {
                let bin = dir.join("prog");
                run(&dir, &[&s3(), way, s, "-o", bin.to_str().unwrap()]);
                run(&dir, &[bin.to_str().unwrap()]);
            }
            got.push(files.iter().map(|f| std::fs::read(dir.join(f)).unwrap()).collect());
        }
        for (w, g) in ways.iter().zip(got.iter()).skip(1) {
            assert!(g == &got[0], "{}: {} wrote other files than the machine", p, w);
        }
    }
}
