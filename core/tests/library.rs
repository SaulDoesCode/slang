#[test]
fn embedded_library_matches_disk() {
    let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
    let mut count = 0;
    for file in std::fs::read_dir(root.join("std")).unwrap() {
        let path = file.unwrap().path();
        if path.extension().and_then(|s| s.to_str()) == Some("s") {
            let key = format!("std/{}", path.file_name().unwrap().to_str().unwrap());
            let text = std::fs::read_to_string(&path).unwrap();
            assert!(
                s3_core::LIB.contains(&(key.as_str(), text.as_str())),
                "{key}"
            );
            count += 1;
        }
    }
    assert_eq!(s3_core::LIB.len(), count);
}

#[test]
fn cli_only_build_discovers_hashed_runtime() {
    let dir = std::path::Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join(format!("runtime-{}", std::process::id()));
    let stage = dir.join("build/s3-core/a3b4/out");
    std::fs::create_dir_all(&stage).unwrap();
    let lib = stage.join("libs3_core-a3b4.rlib");
    std::fs::write(&lib, b"").unwrap();
    std::fs::write(lib.with_extension("rmeta"), b"").unwrap();
    std::fs::write(dir.join("libs3_core.rlib"), b"old").unwrap();
    let (found, _) = s3_core::compile::rlib_near(&dir.join("s3")).unwrap();
    assert_eq!(found, lib);
    std::fs::remove_dir_all(dir).unwrap();
}
