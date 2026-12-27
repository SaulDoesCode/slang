use crate::json::J;
use std::{fs, path::Path};
type R<T> = Result<T, String>;
// Match one component at a time. A complete ** component can consume zero
// or more components. Both tables retain only the previous row.
fn component(pattern: &str, value: &str) -> bool {
    if !pattern.contains(['*', '?']) {
        return pattern == value;
    }
    let mut row = vec![false; value.chars().count() + 1];
    row[0] = true;
    for p in pattern.chars() {
        let mut prev = row[0];
        row[0] &= p == '*';
        for (i, c) in value.chars().enumerate() {
            let hit = if p == '*' {
                row[i] || row[i + 1]
            } else {
                prev && (p == '?' || p == c)
            };
            prev = row[i + 1];
            row[i + 1] = hit;
        }
    }
    *row.last().unwrap()
}
fn matches(pattern: &str, path: &str, budget: &mut usize) -> R<bool> {
    *budget = budget
        .checked_sub((pattern.len() + 1).saturating_mul(path.len() + 1))
        .ok_or("glob work limit")?;
    if pattern.starts_with('/') != path.starts_with('/') {
        return Ok(false);
    }
    let parts: Vec<_> = path.split('/').collect();
    let mut row = vec![false; parts.len() + 1];
    row[0] = true;
    for p in pattern.split('/') {
        if p == "**" {
            for i in 1..row.len() {
                row[i] |= row[i - 1]
            }
        } else {
            for i in (1..row.len()).rev() {
                row[i] = row[i - 1] && component(p, parts[i - 1])
            }
            row[0] = false;
        }
    }
    Ok(row[parts.len()])
}
fn walk(root: &Path, glob: &str, budget: &mut usize) -> R<String> {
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
            } else if kind.is_file() && matches(glob, &path, budget)? {
                files.push(path)
            }
        }
    }
    files.sort_unstable();
    Ok(J::Arr(files.into_iter().map(J::Str).collect()).dump())
}
pub fn call(word: &str, a: &[&str]) -> R<String> {
    if a.iter().any(|s| s.len() > 4096 || s.contains('\0')) {
        return Err("invalid path or pattern".into());
    }
    let mut budget = 64_000_000;
    match word {
        "path_match" => Ok((matches(a[1], a[0], &mut budget)? as u8).to_string()),
        "fs_walk" => walk(Path::new(a[0]), a[1], &mut budget),
        _ => Err("unknown path operation".into()),
    }
}
