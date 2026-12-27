use std::{fs, path::Path};
type R<T> = Result<T, String>;
// Slang applies the pattern and encodes the results.
pub fn names(path: &str) -> R<String> {
    let root = Path::new(path);
    if !fs::symlink_metadata(root)
        .map_err(|e| e.to_string())?
        .is_dir()
    {
        return Err("expected a directory".into());
    }
    let mut pending = vec![String::new()];
    let mut files = vec![];
    let mut count = 0;
    let mut bytes = 0;
    while let Some(dir) = pending.pop() {
        for item in fs::read_dir(root.join(&dir)).map_err(|e| e.to_string())? {
            let item = item.map_err(|e| e.to_string())?;
            let kind = item.file_type().map_err(|e| e.to_string())?;
            let name = item
                .file_name()
                .into_string()
                .map_err(|_| "non-UTF-8 filename")?;
            let path = if dir.is_empty() {
                name
            } else {
                format!("{dir}/{name}")
            };
            count += 1;
            bytes += path.len();
            if count > 100_000 || bytes > crate::data::BYTE_LIMIT {
                return Err("directory walk limit".into());
            }
            if kind.is_dir() {
                pending.push(path)
            } else if kind.is_file() {
                files.push(path)
            }
        }
    }
    files.sort_unstable();
    Ok(files.join("\0"))
}
