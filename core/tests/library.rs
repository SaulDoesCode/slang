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
